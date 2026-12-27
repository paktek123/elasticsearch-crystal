require "../spec_helper_base"
require "log/spec"
require "socket"
require "./support/pki"

# `:proxy` against a local stand-in proxy (no cluster).
module ProxySpec
  record Seen, request_line : String, headers : HTTP::Headers

  BODY     = %({"tagline":"You Know, for Search"})
  PASSWORD = "p@ss/word"
  # "user:p%40ss%2Fword", percent-decoded
  CREDENTIALS   = "user:p%40ss%2Fword@"
  AUTHORIZATION = "Basic #{Base64.strict_encode("user:#{PASSWORD}")}"

  # Answers plain requests itself. `CONNECT` is tunnelled to `upstream` on 127.0.0.1,
  # whatever host was asked for. `status` other than 200 refuses everything.
  class StandInProxy
    getter seen = [] of Seen
    getter port : Int32

    def initialize(@upstream : Int32? = nil, @status : Int32 = 200, @reply : String? = nil)
      @server = TCPServer.new("127.0.0.1", 0)
      @port = @server.local_address.port
      spawn do
        while socket = @server.accept?
          spawn serve(socket)
        end
      end
    end

    def url(userinfo = "") : String
      "http://#{userinfo}127.0.0.1:#{port}"
    end

    def close
      @server.close
    end

    private def serve(socket : TCPSocket)
      while line = socket.gets
        headers = HTTP::Headers.new
        while (header = socket.gets) && !header.empty?
          name, _, value = header.partition(':')
          headers.add(name, value.strip)
        end
        headers["Content-Length"]?.try { |size| socket.skip(size.to_i) }
        @seen << Seen.new(line, headers)

        if reply = @reply
          socket << reply
          break socket.flush
        elsif line.starts_with?("CONNECT ") && @status == 200
          break tunnel(socket)
        end
        socket << "HTTP/1.1 " << @status << " Status\r\nContent-Type: application/json\r\n"
        socket << "Content-Length: " << BODY.bytesize << "\r\n\r\n" << BODY
        socket.flush
      end
    rescue IO::Error
      # The client closed the connection
    ensure
      socket.close
    end

    private def tunnel(client : TCPSocket)
      upstream = TCPSocket.new("127.0.0.1", @upstream.not_nil!)
      client << "HTTP/1.1 200 Connection established\r\n\r\n"
      client.flush
      done = Channel(Nil).new
      spawn do
        relay(upstream, client)
        done.send(nil)
      end
      relay(client, upstream)
      done.receive
      upstream.close
    end

    private def relay(from : TCPSocket, to : TCPSocket)
      buffer = Bytes.new(4096)
      while (size = from.read(buffer)) > 0
        to.write(buffer[0, size])
        to.flush
      end
    rescue IO::Error
    ensure
      to.close
    end
  end

  def self.with_proxy(upstream = nil, status = 200, reply = nil, &)
    proxy = StandInProxy.new(upstream, status, reply)
    begin
      yield proxy
    ensure
      proxy.close
    end
  end

  # A client for a host that does not resolve, so only the proxy can reach it.
  def self.client(proxy_url : String, extra = {} of Symbol => String)
    settings = Elasticsearch::API::Common::Settings{:host => "elasticsearch.test", :port => 9200, :proxy => proxy_url}
    extra.each { |key, value| settings[key] = value }
    Elasticsearch::API::Client.new(settings)
  end
end

describe "Elasticsearch::API::Client :proxy" do
  describe "plain http" do
    it "sends absolute-form request lines and Proxy-Authorization over pooled connections" do
      ProxySpec.with_proxy do |proxy|
        client = ProxySpec.client(proxy.url(ProxySpec::CREDENTIALS))
        client.info.to_s.should contain "You Know"
        client.search({:index => "logs", :size => 1, :body => {"size" => 1}})
        client.info({:request_timeout => 5})
        client.perform_request("GET", "_cat/indices") { |response| response.body_io.gets_to_end }
        client.close

        proxy.seen.map(&.request_line).should eq([
          "GET http://elasticsearch.test:9200/ HTTP/1.1",
          "GET http://elasticsearch.test:9200/logs/_search?size=1 HTTP/1.1",
          "GET http://elasticsearch.test:9200/ HTTP/1.1",
          "GET http://elasticsearch.test:9200/_cat/indices HTTP/1.1",
        ])
        proxy.seen.each do |seen|
          seen.headers["Proxy-Authorization"].should eq(ProxySpec::AUTHORIZATION)
          seen.headers["Host"].should eq("elasticsearch.test:9200")
        end
      end
    end

    it "sends no Proxy-Authorization without credentials, also for every node of :hosts" do
      ProxySpec.with_proxy do |proxy|
        client = Elasticsearch::API::Client.new({:hosts => ["http://one.test:9200", "http://two.test:9201"], :proxy => proxy.url})
        2.times { client.info }
        client.close

        proxy.seen.map(&.request_line).sort.should eq(["GET http://one.test:9200/ HTTP/1.1", "GET http://two.test:9201/ HTTP/1.1"])
        proxy.seen.any?(&.headers.has_key?("Proxy-Authorization")).should be_false
      end
    end

    it "raises ConnectionError on 407 without leaking the password" do
      ProxySpec.with_proxy(status: 407) do |proxy|
        client = ProxySpec.client(proxy.url(ProxySpec::CREDENTIALS))
        error = expect_raises(Elasticsearch::ConnectionError, "Proxy authentication required") { client.info }
        expect_raises(Elasticsearch::ConnectionError, "Proxy authentication required") do
          client.perform_request("GET", "_cat/indices") { }
        end
        error.inspect_with_backtrace.should_not contain "p@ss"
        # not retried
        proxy.seen.size.should eq(2)
        client.close
      end
    end
  end

  it "sniffs through the proxy and reaches a sniffed node through it" do
    body = %({"tagline":"You Know, for Search","nodes":{"a":{"http":{"publish_address":"sniffed.test:9201"}}}})
    reply = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nConnection: close\r\n" \
            "Content-Length: #{body.bytesize}\r\n\r\n#{body}"
    ProxySpec.with_proxy(reply: reply) do |proxy|
      client = ProxySpec.client(proxy.url, {:sniff_on_start => "true"})
      client.perform_request("GET", "_search")
      client.close

      proxy.seen.map(&.request_line).should eq([
        "GET http://elasticsearch.test:9200/_nodes/_all/http HTTP/1.1",
        "GET http://sniffed.test:9201/_search HTTP/1.1",
      ])
    end
  end

  describe "retries" do
    it "does not retry a 407 to CONNECT, for any method or form" do
      ProxySpec.with_proxy(status: 407) do |proxy|
        client = ProxySpec.client(proxy.url, {:scheme => "https"})
        {"GET", "POST"}.each do |method|
          expect_raises(Elasticsearch::ConnectionError, "HTTP 407") { client.perform_request(method, "idx") }
          expect_raises(Elasticsearch::ConnectionError, "HTTP 407") { client.perform_request(method, "idx") { } }
        end
        proxy.seen.size.should eq(4)
        client.close
      end
    end

    it "retries a POST that was never sent because the proxy refused the connection" do
      server = TCPServer.new("127.0.0.1", 0)
      url = "http://127.0.0.1:#{server.local_address.port}"
      server.close

      client = ProxySpec.client(url)
      expect_raises(Elasticsearch::ConnectionError) { client.perform_request("POST", "idx/_doc") }
      client.node_pool.nodes.first.failures.should eq(4)
      expect_raises(Elasticsearch::ConnectionError) { client.perform_request("POST", "idx/_search") { } }
      client.node_pool.nodes.first.failures.should eq(8)
      client.close
    end
  end

  describe "https" do
    if SpecPKI::OPENSSL.nil?
      pending "tunnels through CONNECT (openssl not found)" { }
    else
      it "tunnels through CONNECT, verifies the target and keeps the proxy credentials from it" do
        SpecPKI.with_pki do |pki|
          pki.leaf("leaf", "ca", sans: "DNS:elasticsearch.test")
          origin = [] of HTTP::Headers
          pki.serve(["leaf", "ca"], seen: origin) do |upstream|
            ProxySpec.with_proxy(upstream) do |proxy|
              [{:ca_file => pki.path("ca.crt")}, {:ca_fingerprint => pki.fingerprint("ca")}].each do |trust|
                client = ProxySpec.client(proxy.url(ProxySpec::CREDENTIALS), trust.to_h.merge({:scheme => "https"}))
                2.times { client.info.to_s.should contain "You Know" }
                client.close
              end

              proxy.seen.map(&.request_line).should eq(["CONNECT elasticsearch.test:9200 HTTP/1.1"] * 2)
              proxy.seen.each(&.headers["Proxy-Authorization"].should(eq(ProxySpec::AUTHORIZATION)))
              origin.size.should eq(4)
              origin.any?(&.has_key?("Proxy-Authorization")).should be_false
            end
          end
        end
      end

      it "rejects an untrusted or wrongly named certificate behind the tunnel" do
        SpecPKI.with_pki do |pki|
          pki.ca("other-ca")
          pki.leaf("elsewhere", "ca", sans: "DNS:elsewhere.test")
          pki.leaf("untrusted", "other-ca", sans: "DNS:elasticsearch.test")
          origin = [] of HTTP::Headers
          {["elsewhere", "ca"], ["untrusted", "other-ca"]}.each do |chain|
            pki.serve(chain, seen: origin) do |upstream|
              ProxySpec.with_proxy(upstream) do |proxy|
                client = ProxySpec.client(proxy.url, {:scheme => "https", :ca_file => pki.path("ca.crt")})
                expect_raises(OpenSSL::SSL::Error) { client.info }
                client.close
              end
            end
          end
          origin.should be_empty
        end
      end
    end

    it "raises ConnectionError when the proxy refuses or garbles CONNECT" do
      {
        {407, nil, "HTTP 407"},
        {403, nil, "HTTP 403"},
        {200, "", "closed the connection"},
        {200, "secret-echo\r\n\r\n", "Invalid response"},
      }.each do |(status, reply, message)|
        ProxySpec.with_proxy(status: status, reply: reply) do |proxy|
          client = ProxySpec.client(proxy.url(ProxySpec::CREDENTIALS), {:scheme => "https"})
          error = expect_raises(Elasticsearch::ConnectionError, message) { client.info }
          error.inspect_with_backtrace.should_not contain "p@ss"
          error.inspect_with_backtrace.should_not contain "secret-echo"
          client.close
        end
      end
    end
  end

  describe "credentials" do
    it "are not shown by inspect, to_s, pp, settings or logs" do
      ProxySpec.with_proxy do |proxy|
        Log.capture("elasticsearch") do |logs|
          client = ProxySpec.client(proxy.url(ProxySpec::CREDENTIALS))
          client.info
          objects = {client, client.indices, client.config, client.config.proxy, client.node_pool, client.pool,
                     client.pool.new_client, client.settings}
          output = String.build do |io|
            objects.each do |object|
              io << object.inspect << object.to_s
              PrettyPrint.format(object, io, 80)
            end
          end
          client.close

          logs.check(:debug, /GET/)
          output += logs.entry.message
          output.should contain "[REDACTED]@127.0.0.1"
          {"p@ss", "p%40ss", ProxySpec::AUTHORIZATION.lchop("Basic ")}.each { |secret| output.should_not contain secret }
        end
      end
    end

    it "are redacted from the settings even when not percent-encoded" do
      {"http://user:se@cr/et@proxy:3128", "user:se@cr/et@proxy:3128"}.each do |url|
        redacted = Elasticsearch::API::Auth.redact({:proxy => url})[:proxy]
        redacted.should_not contain "se@"
        redacted.should_not contain "et@"
        redacted.should end_with "[REDACTED]@proxy:3128"
      end
    end

    it "are not echoed when the URL is rejected" do
      ["https://user:hunter2@proxy:3128", "user:hunter2@proxy:3128", "http://user:hunter2/x@proxy",
       "http://user:hunter2#x@proxy", "http://user:hunter2@", "http://user:hunter2@proxy:99999",
       "http://user:hunter2@proxy/path", "http://user:hunt@er2@proxy:3128",
       "http://user:hunter2@pro xy:3128", ""].each do |url|
        error = expect_raises(ArgumentError, ":proxy is not a valid URL") { ProxySpec.client(url) }
        error.inspect_with_backtrace.should_not contain "hunter2"
        error.inspect_with_backtrace.should_not contain "er2@"
      end
    end

    it "defaults to port 80" do
      ProxySpec.client("http://proxy.test").config.proxy.not_nil!.port.should eq(80)
    end
  end
end
