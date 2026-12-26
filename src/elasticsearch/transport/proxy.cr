require "base64"
require "uri"
require "./connection"

module Elasticsearch
  module Transport
    # Raised when the `:proxy` refuses a request or a `CONNECT` tunnel. It reaches
    # the caller as `Elasticsearch::ConnectionError`. Its messages never contain the
    # proxy credentials or anything the proxy sent besides a status code.
    class ProxyError < IO::Error
      # The proxy rejected the credentials (407), so trying again cannot help.
      getter? authentication_required : Bool

      def initialize(message : String, @authentication_required : Bool = false)
        super(message)
      end
    end

    # The HTTP proxy given by the `:proxy` setting.
    class Proxy
      getter host : String
      getter port : Int32
      # Value of the `Proxy-Authorization` header, nil without credentials.
      getter authorization : String?

      def initialize(@host : String, @port : Int32, @authorization : String? = nil)
      end

      # Parses `http://[user[:password]@]host[:port]` (port 80 by default); user and
      # password are percent-decoded. The value is never echoed in errors, since it
      # may hold a password.
      def self.parse(value) : Proxy
        uri = begin
          URI.parse(value) if value.is_a?(String)
        rescue URI::Error
          nil
        end
        host = uri.try(&.hostname).to_s
        port = uri.try(&.port) || 80
        # An unencoded `@` in the password would leave its tail in the host
        unless uri && uri.scheme.try(&.downcase) == "http" && !host.empty? && (1..65535).includes?(port) &&
               !host.each_char.any? { |c| c == '@' || c.whitespace? || c.control? } &&
               uri.path.in?("", "/") && !uri.query && !uri.fragment
          raise ArgumentError.new(":proxy is not a valid URL, expected http://[user:password@]host[:port] (value not shown)")
        end
        if info = uri.userinfo
          user, _, password = info.partition(':')
          authorization = "Basic #{Base64.strict_encode("#{URI.decode(user)}:#{URI.decode(password)}")}"
        end
        new(host, port, authorization)
      end

      def inspect(io : IO) : Nil
        io << "#<" << self.class.name << " http://"
        io << "[REDACTED]@" if @authorization
        io << @host << ':' << @port << '>'
      end

      def to_s(io : IO) : Nil
        inspect(io)
      end

      # `pp` would otherwise print the instance variables.
      def pretty_print(pp) : Nil
        pp.text(inspect)
      end
    end

    # A `Connection` that reaches its target through a `Proxy`: with TLS through a
    # `CONNECT` tunnel (the handshake and certificate checks are those of the target),
    # otherwise by sending the proxy requests with an absolute-form target.
    class ProxiedClient < Connection
      def initialize(host : String, port : Int32, tls : OpenSSL::SSL::Context::Client?, @proxy : Proxy)
        super(host, port, tls)
      end

      def exec(request : HTTP::Request)
        check_proxy_status(super(prepare(request)))
      end

      def exec(request : HTTP::Request, &)
        super(prepare(request)) do |response|
          yield check_proxy_status(response)
        end
      end

      private def check_proxy_status(response : HTTP::Client::Response) : HTTP::Client::Response
        # Through a tunnel the answer comes from the target, not the proxy
        raise ProxyError.new("Proxy authentication required (HTTP 407)", true) if !@tls && response.status_code == 407
        response
      end

      # The request to write. Through a tunnel it is unchanged, so the proxy
      # credentials never reach the target. The caller's request is not modified.
      private def prepare(request : HTTP::Request) : HTTP::Request
        return request if @tls
        absolute = HTTP::Request.new(request.method, "http://#{authority}#{request.resource}",
          request.headers, request.body, request.version)
        @proxy.authorization.try { |value| absolute.headers["Proxy-Authorization"] = value }
        absolute
      end

      # `host:port` of the target, with brackets around an IPv6 address.
      private def authority : String
        # Whitespace or control characters would change the meaning of the request line
        raise ProxyError.new("Invalid target host") if @host.each_char.any? { |c| c.whitespace? || c.control? }
        host = @host.includes?(':') && !@host.starts_with?('[') ? "[#{@host}]" : @host
        "#{host}:#{@port}"
      end

      # Like `HTTP::Client#io`, but connects to the proxy.
      private def connect : Nil
        @io = connect_through_proxy
      end

      private def connect_through_proxy : IO
        socket = TCPSocket.new(@proxy.host, @proxy.port, @dns_timeout, @connect_timeout)
        begin
          socket.read_timeout = @read_timeout if @read_timeout
          socket.write_timeout = @write_timeout if @write_timeout
          socket.sync = false
          return socket unless tls = @tls

          open_tunnel(socket)
          hostname = @host.lchop('[').rchop(']').rchop('.')
          OpenSSL::SSL::Socket::Client.new(socket, context: tls, sync_close: true, hostname: hostname)
        rescue ex
          socket.close
          raise ex
        end
      end

      private def open_tunnel(socket : TCPSocket) : Nil
        target = authority
        socket << "CONNECT " << target << " HTTP/1.1\r\nHost: " << target << "\r\n"
        @proxy.authorization.try { |value| socket << "Proxy-Authorization: " << value << "\r\n" }
        socket << "\r\n"
        socket.flush

        status = begin
          HTTP::Client::Response.from_io?(socket, ignore_body: true, decompress: false).try(&.status_code)
        rescue ex : IO::Error
          raise ex
        rescue
          # The parser's message quotes what the proxy sent
          raise ProxyError.new("Invalid response from the proxy to CONNECT #{target}")
        end
        raise ProxyError.new("Proxy closed the connection during CONNECT #{target}") unless status
        unless (200..299).includes?(status)
          raise ProxyError.new("Proxy refused CONNECT #{target} (HTTP #{status})", status == 407)
        end
      end
    end
  end
end
