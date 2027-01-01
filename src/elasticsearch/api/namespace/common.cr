require "compress/gzip"
require "http/client"
require "json"
require "../../errors"
require "../../instrumentation"
require "../../transport/limited_body"
require "../../transport/node_pool"
require "../../transport/sniffer"
require "../../transport/stream_body"
require "../auth"
require "../version"
require "../errors"
require "./config"

module Elasticsearch
  Log = ::Log.for("elasticsearch")

  module API
    module Common
      module Actions; end

      module Constants
        DEFAULT_SERIALIZER = JSON

        COMMON_PARAMS = [
          :ignore,            # Client specific parameters
          :request_timeout,   # Client specific: per request timeout in seconds, never a query parameter
          :index, :type, :id, # :index/:type/:id
          :body,              # Request body
          :node_id,           # Cluster
          :name,              # Alias, template, settings, warmer, ...
          :field,             # Get field mapping
          :opaque_id,         # Client specific: sent as X-Opaque-Id, never as a query parameter
        ]

        COMMON_QUERY_PARAMS = [
          :ignore,      # Client specific parameters
          :format,      # Search, Cat, ...
          :pretty,      # Pretty-print the response
          :human,       # Return numeric values in human readable format
          :filter_path, # Filter the JSON response
          :error_trace, # Include the stack trace in error responses
        ]

        # Arguments that only build the URL path; never forwarded as query params on POST or PUT
        POST_PATH_ONLY_PARAMS = ["index", "type", "id", "node_id", "name", "field"]

        HTTP_GET          = "GET"
        HTTP_HEAD         = "HEAD"
        HTTP_POST         = "POST"
        HTTP_PUT          = "PUT"
        HTTP_DELETE       = "DELETE"
        UNDERSCORE_SEARCH = "_search"
        UNDERSCORE_ALL    = "_all"
      end

      # Raised when a JSON accessor is used on a response whose body is not JSON.
      class NotJsonError < Exception; end

      # Full response of an API call, returned by the `*_with_meta` actions.
      class Response
        getter status : Int32
        getter body : JSON::Any | String
        getter headers : HTTP::Headers
        getter warnings : Array(String)

        def initialize(@status : Int32, @body : JSON::Any | String, @headers : HTTP::Headers)
          @warnings = Response.parse_warnings(@headers.get?("Warning"))
        end

        # Extracts the message of each warning in the `Warning` headers
        # (`299 Elasticsearch-7.10.0-abc "message" "date"`). A header value
        # folded by a proxy into one comma-separated value yields one entry per warning.
        def self.parse_warnings(values : Array(String)?) : Array(String)
          return [] of String if values.nil?
          warnings = [] of String
          values.each do |value|
            found = false
            value.scan(/\d{3}\s+\S+\s+"((?:[^"\\]|\\.)*)"(?:\s+"(?:[^"\\]|\\.)*")?/) do |m|
              found = true
              warnings << m[1].gsub(/\\(.)/, "\\1")
            end
            warnings << value unless found
          end
          warnings
        end

        def [](key)
          json[key]
        end

        def []?(key)
          json[key]?
        end

        private def json : JSON::Any
          case b = @body
          when JSON::Any then b
          else
            raise NotJsonError.new("Response body is not JSON (status #{@status}, content type #{@headers["Content-Type"]?.inspect})")
          end
        end
      end

      alias JsonResponse = Response

      alias Settings = Hash(Symbol, String | Int32 | Float64 | Bool | Hash(String, String) | Array(String) | Array(Int32) | Elasticsearch::Instrumentation | Elasticsearch::TokenProvider)

      class Client
        @product_verified = false
        @pool_lock = Mutex.new
        @node_pool : Elasticsearch::Transport::NodePool?
        @settings : Settings
        @config : Config

        # Accepts any settings hash literal, e.g. `{:host => "localhost", :port => 9200}`.
        def initialize(settings : Hash(Symbol, _))
          @settings = Config.normalize(settings)
          # Built eagerly so invalid settings fail at construction time
          @config = Config.new(@settings)
          @authorization = Elasticsearch::API::Auth.authorization_header(@settings)
        end

        # Connection configuration derived from the settings
        getter config : Config

        # Never print the settings hash, it may contain credentials
        def inspect(io : IO) : Nil
          io << "#<" << self.class.name << " settings=" << Elasticsearch::API::Auth.redact(@settings).inspect << ">"
        end

        def to_s(io : IO) : Nil
          inspect(io)
        end

        # `pp` would otherwise print the instance variables, credentials included.
        def pretty_print(pp) : Nil
          pp.text(inspect)
        end

        # Returns a lightweight child client of the same class that shares this client's
        # settings and applies the given options to every request, including those made
        # through its namespaces. Child headers are merged over this client's `:headers`
        # setting; this client is not modified.
        #
        #     child = client.with_options(headers: {"X-Team" => "search"}, request_timeout: 5)
        #     child.indices.create({:index => "test_index"})
        #
        # `request_timeout` (seconds or a `Time::Span`, rounded up to whole seconds) applies to
        # connect and read. `opaque_id` is sent as `X-Opaque-Id` on every request.
        #
        # `api_key` (`Authorization: ApiKey ...`), `bearer_token` (`Bearer ...`) or `user` with
        # `password` (basic auth) replaces any client-level credentials, including
        # `:token_provider`. Only one kind, or an `Authorization` entry in `headers`, can be given
        # in a call; the header replaces client-level credentials too, except a `:token_provider`,
        # with which it raises `ArgumentError`. Over plain `http` all of them are refused
        # unless the client was built with `:allow_insecure_auth => true`.
        #
        # `ignore` lists statuses that are not raised, for every request; an `:ignore` argument
        # on a call replaces it. `max_retries`, `retry_on_status`, `retry_on_timeout`,
        # `retry_backoff_base` and `retry_backoff_cap` are the client settings of the same names,
        # validated the same way. Options left out are inherited.
        def with_options(headers : Hash(String, String)? = nil, request_timeout : (Number | Time::Span)? = nil, opaque_id : String? = nil, api_key : String? = nil,
                         ignore : (Int32 | Array(Int32))? = nil, max_retries : (Int32 | String)? = nil, retry_on_status : Array(Int32)? = nil,
                         retry_on_timeout : (Bool | String)? = nil, retry_backoff_base : (Number | String)? = nil, retry_backoff_cap : (Number | String)? = nil,
                         bearer_token : String? = nil, user : String? = nil, password : String? = nil)
          new_credentials = credential_settings(api_key, bearer_token, user, password)
          child_settings = Settings.new
          @settings.each { |k, v| child_settings[k] = v }

          # Header names are case-insensitive: a child entry replaces any inherited entry
          # with the same name, whatever its case.
          inherited = {} of String => String
          if existing = @settings[:headers]?
            existing.as(Hash(String, String)).each { |k, v| inherited[k] = v }
          end

          if headers
            @config.check_authorization_scheme(headers)
            if new_credentials && authorization_header?(headers)
              raise ArgumentError.new("Pass either api_key, bearer_token, user and password, or an Authorization header, not both")
            end
            # Like the other auth options it takes the place of the parent's. A
            # `:token_provider` is kept, as it cannot be combined with the header.
            if authorization_header?(headers) && !@settings[:token_provider]?
              replace_credentials(child_settings, inherited, Settings.new)
            end
            headers.each do |name, value|
              inherited.reject! { |k, _| k.downcase == name.downcase }
              inherited[name] = value
            end
          end

          if new_credentials
            replace_credentials(child_settings, inherited, new_credentials)
          end

          # Never share the parent's headers Hash with the child.
          child_settings[:headers] = inherited unless inherited.empty? && !@settings.has_key?(:headers)

          case request_timeout
          when Time::Span then child_settings[:request_timeout] = Math.max(1, request_timeout.total_seconds.ceil.to_i)
          when Number     then child_settings[:request_timeout] = Math.max(1, request_timeout.ceil.to_i)
          end
          child_settings[:opaque_id] = opaque_id if opaque_id

          # `0` and `false` are values that override the parent's, only nil is left out
          child_settings[:max_retries] = max_retries unless max_retries.nil?
          child_settings[:retry_on_status] = retry_on_status.dup if retry_on_status
          child_settings[:retry_on_timeout] = retry_on_timeout unless retry_on_timeout.nil?
          {retry_backoff_base: retry_backoff_base, retry_backoff_cap: retry_backoff_cap}.each do |key, value|
            case value
            when String then child_settings[key] = value
            when Number then child_settings[key] = value.to_f64
            end
          end

          # Kept in the settings so that namespace clients, built from them, get it too
          child_settings[:default_ignore] = parse_ignore(ignore) unless ignore.nil?

          child = self.dup
          child.apply_child_settings(child_settings)
          child
        end

        protected def apply_child_settings(settings : Settings) : Nil
          @config = Config.new(settings) # validates the settings
          @settings = settings
          @authorization = Elasticsearch::API::Auth.authorization_header(settings)
          # The child opens its own connections (lazily) with its own timeouts; close it
          # with `close` like any client. It never shares the parent's pool.
          @node_pool = nil
          reset_namespaces
        end

        # The settings for the credentials given to `with_options`, nil when there are none.
        # Errors never include a value.
        private def credential_settings(api_key : String?, bearer_token : String?, user : String?, password : String?) : Settings?
          if user.nil? != password.nil?
            raise ArgumentError.new("Pass both user and password, or neither")
          end
          if {api_key, bearer_token, user}.count { |value| !value.nil? } > 1
            raise ArgumentError.new("Pass only one of api_key, bearer_token, or user and password")
          end
          # Checked here because the stdlib error would quote the offending character.
          if {api_key, bearer_token}.any? { |value| value && value.each_char.any?(&.control?) }
            raise ArgumentError.new("api_key and bearer_token must not contain control characters")
          end

          credentials = Settings.new
          credentials[:api_key] = api_key if api_key
          credentials[:bearer_token] = bearer_token if bearer_token
          if user && password
            raise ArgumentError.new("user must not be empty") if user.empty?
            credentials[:user] = user
            credentials[:password] = password
          end
          credentials unless credentials.empty?
        end

        # Removes every client-level credential from the child's settings and headers,
        # then adds the new ones. The https/allow_insecure_auth policy is enforced when
        # the child is built.
        private def replace_credentials(settings : Settings, headers : Hash(String, String), credentials : Settings) : Nil
          headers.reject! { |name, _| name.downcase == "authorization" }
          # Keep the parent's effective scheme: adding a credential must not silently switch to https.
          settings[:scheme] = @config.scheme unless settings[:scheme]? || settings[:cloud_id]?
          {:api_key, :api_key_id, :bearer_token, :token_provider, :user, :password}.each { |key| settings.delete(key) }
          # Credentials in :url would be read again when the child is built.
          if url = settings[:url]?
            uri = URI.parse(url.to_s)
            uri.user = uri.password = nil
            settings[:url] = uri.to_s
          end
          credentials.each { |key, value| settings[key] = value }
        end

        private def authorization_header?(headers : Hash(String, String)) : Bool
          headers.keys.any? { |name| name.downcase == "authorization" }
        end

        # Overridden by the top-level client to drop memoized namespace clients.
        protected def reset_namespaces : Nil
        end

        # Closes all pooled connections. The client can not be used afterwards.
        def close : Nil
          close_pool
        end

        # Same as `close`, under a name that no API action can shadow (`indices.close`
        # is the close-index API on the indices namespace client).
        def close_pool : Nil
          @pool_lock.synchronize { @node_pool }.try &.close
        end

        # The connection pool of the first node, the only one unless `:hosts` is set.
        def pool : Elasticsearch::Transport::Pool
          node_pool.nodes.first.pool
        end

        # Lazily built pools of persistent connections, one per node, see `:hosts`,
        # `:pool_size`, `:connect_timeout`, `:request_timeout`, `:max_idle_time` and `:max_response_size` settings.
        # Built under a lock so that parallel first requests all get the same pools.
        def node_pool : Elasticsearch::Transport::NodePool
          sniffer = nil
          nodes = @pool_lock.synchronize do
            @node_pool ||= begin
              # hosts, ports and TLS come from `config`, so Cloud ID and https clients
              # connect (and send their credentials) exactly as the unpooled transport did.
              pools = config.nodes.map { |(host, port)| build_pool(host, port) }
              built = Elasticsearch::Transport::NodePool.new(pools, config.dead_node_backoff_factor, config.max_dead_node_backoff)
              sniffer = build_sniffer(built)
              built
            end
          end
          # Outside the lock: a sniff on start must not block `close` or other fibers
          sniffer.try &.start
          nodes
        end

        private def build_pool(host : String, port : Int32) : Elasticsearch::Transport::Pool
          Elasticsearch::Transport::Pool.new(
            host,
            port,
            (@settings[:pool_size]? || 10).to_s.to_i,
            seconds(@settings[:connect_timeout]?),
            seconds(@settings[:request_timeout]?),
            config.tls_context,
            config.proxy,
            config.max_idle_time,
            config.max_response_size)
        end

        # Nil unless one of the sniffing settings is on.
        private def build_sniffer(nodes : Elasticsearch::Transport::NodePool) : Elasticsearch::Transport::Sniffer?
          return unless config.sniff_on_start? || config.sniff_on_node_failure? || config.sniff_interval
          base = build_headers(has_body: false)
          # Called for each sniff request, so that a token is never reused once expired
          headers = -> do
            request_headers = base.dup
            apply_authorization(request_headers)
            request_headers
          end
          Elasticsearch::Transport::Sniffer.new(
            nodes, config.nodes, headers, ->(host : String, port : Int32) { build_pool(host, port) },
            config.sniff_timeout, config.min_delay_between_sniffing, config.sniff_on_start?,
            config.sniff_on_node_failure?, config.sniff_interval)
        end

        private def seconds(value) : Float64?
          value.try &.to_s.to_f?
        end

        # Builds the headers for one request: defaults, then the client `:headers`
        # setting, then the per-request `headers` (later ones win, case-insensitively).
        # `ndjson: true` makes the default Content-Type `application/x-ndjson`.
        # Raises ArgumentError when a header name or value contains CR or LF.
        #
        # With the `:compatibility_version` setting, `Accept` is the versioned JSON vendor
        # media type and `Content-Type` (only when a body is actually sent, on any method)
        # is the versioned JSON, or NDJSON for `ndjson` requests, vendor media type.
        #
        # With `:server_mode => :serverless` the `elastic-api-version` header is added,
        # the media types are the plain ones and `:compatibility_version` is not applied.
        def build_headers(headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, has_body : Bool = true, ndjson : Bool = false) : HTTP::Headers
          result = HTTP::Headers.new
          serverless = config.serverless?
          compat_version = @settings[:compatibility_version]? unless serverless
          if serverless
            result["elastic-api-version"] = Elasticsearch::API::SERVERLESS_API_VERSION
            result["Accept"] = "application/json"
          end
          if compat_version
            kind = ndjson ? "x-ndjson" : "json"
            result["Accept"] = "application/vnd.elasticsearch+json; compatible-with=#{compat_version}"
            result["Content-Type"] = "application/vnd.elasticsearch+#{kind}; compatible-with=#{compat_version}" if has_body
          else
            result["Content-Type"] = ndjson ? "application/x-ndjson" : "application/json"
          end
          result["User-Agent"] = "elasticsearch-crystal/#{Elasticsearch::API::VERSION} (Crystal #{Crystal::VERSION})"
          if @settings[:enable_meta_header]? != false
            result["x-elastic-client-meta"] = "es=#{Elasticsearch::API::VERSION},cr=#{Crystal::VERSION},t=#{Elasticsearch::API::VERSION}"
          end

          if authorization = @authorization
            result["Authorization"] = authorization
          end

          if opaque_id
            prefix = @settings[:opaque_id_prefix]?
            result["X-Opaque-Id"] = prefix ? "#{prefix}#{opaque_id}" : opaque_id
          end

          client_headers = @settings[:headers]?
          client_headers.as(Hash(String, String)).each { |k, v| result[k] = v } if client_headers
          headers.each { |k, v| result[k] = v } if headers

          result.each do |name, values|
            if name.empty? || name.matches?(/[\r\n]/) || values.any?(&.matches?(/[\r\n]/))
              raise ArgumentError.new("Invalid header '#{name.inspect}': CR and LF are not allowed")
            end
          end
          result
        end

        # Normalizes params to a URL-encoded query string. Booleans become
        # "true"/"false"; nil becomes an empty value.
        def self.build_query(params) : String
          HTTP::Params.build do |query|
            params.each do |k, v|
              key = k.to_s
              # `match[]`-style params are repeated, once per value
              if v.is_a?(Array) && key.ends_with?("[]")
                v.each { |item| query.add(key, item.to_s) }
              else
                query.add(key, v.to_s)
              end
            end
          end
        end

        # The query parameter sent for an argument: an Array becomes a comma-separated
        # list, except for `match[]`-style keys, which keep one value per element.
        # For other keys, raises ArgumentError for an empty Array or a blank element.
        #
        # :nodoc:
        def self.query_value(key : String, value) : String | Array(String)
          value = value.raw if value.is_a?(JSON::Any)
          return value.to_s unless value.is_a?(Array)
          items = value.map(&.to_s)
          return items if key.ends_with?("[]")
          if items.empty? || items.any?(&.split(',').any?(&.blank?))
            raise ArgumentError.new("Argument '#{key}' must not be empty or contain blank values")
          end
          items.join(",")
        end

        # Builds "path" or "path?query" (no trailing "?" when params are empty).
        def self.build_url(path, params) : String
          query = build_query(params)
          query.empty? ? path.to_s : "#{path}?#{query}"
        end

        # Wraps an HTTP response; a missing Content-Type is treated as non-JSON,
        # and an empty body is never passed to the JSON parser.
        def self.parse_response(result : HTTP::Client::Response, method = "GET")
          content_type = result.headers["Content-Type"]?
          body = result.body.to_s
          # The streaming APIs answer a failed request with an SSE-framed `error` event
          if result.status_code >= 400 && content_type.try(&.includes?("text/event-stream"))
            if error = sse_error(body)
              return Response.new result.status_code, error, result.headers
            end
          end
          if content_type && (content_type.includes?("application/json") || content_type.includes?("+json")) && method != "HEAD" && !body.strip.empty?
            Response.new result.status_code, JSON.parse(body), result.headers
          else
            Response.new result.status_code, body, result.headers
          end
        end

        # The payload of the `error` event in an SSE body, or nil if there is none.
        private def self.sse_error(body : String) : JSON::Any?
          Elasticsearch::Helpers::ServerSentEvents.each(IO::Memory.new(body)) do |event, type|
            return event if type == "error"
          end
          nil
        rescue JSON::ParseException
          nil
        end

        # `endpoint` is the API name reported to logs and `:instrumentation`. It defaults
        # to the name of the calling action, taken from `caller_path`.
        #
        # A failed request is retried on the next node, see the `:max_retries`,
        # `:retry_on_status` and `:retry_on_timeout` settings, after a delay if
        # `:retry_backoff_base` and `:retry_backoff_cap` are set. Logs, hooks and the
        # raised error are those of the last attempt.
        #
        # Pass `retry: false` for a request that must not run twice, such as a PUT that
        # triggers work. Like a POST, it is then retried only if it was never sent.
        def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, ndjson : Bool = false, endpoint : String? = nil, caller_path : String = __FILE__, retry : Bool = true)
          target, request_headers, wire_body, request_timeout, ignore, send_body = prepare_request(method, path, params, body, headers, opaque_id, ndjson)

          instrument(endpoint || endpoint_name(caller_path), method.to_s, target, send_body) do |event|
            response = exchange_with_retries(event, method.to_s, target, request_headers, wire_body, request_timeout, ignore, delivery_for(method.to_s, retry))
            record_response(event, response)
            trace_body("response", event.path, response.body)

            verify_product(response)

            final_response = Client.parse_response(response, method)
            log_warnings(final_response.warnings)

            raise_on_error(final_response, ignore)

            final_response
          rescue e : IO::Error | OpenSSL::SSL::Error
            raise transport_error(e)
          end
        end

        # Streaming form: yields the `HTTP::Client::Response` before its body has been
        # read, so read it from `response.body_io`, which is only valid inside the block.
        # Returns the value of the block.
        #
        # 4xx/5xx responses are read and raised as by the non-block form, without calling
        # the block; a status listed in `:ignore` does not call it either and returns nil.
        # Retries work as in the non-block form, but only before the block is called.
        # `:max_response_size` applies to error bodies only, not to what the block reads.
        # Failures while reading `body_io` raise `ConnectionTimeout` or `ConnectionError`;
        # other exceptions from the block are not rewritten.
        #
        # The connection is held until the block ends. It goes back to the pool if the body
        # was read to the end, and is closed otherwise.
        def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, ndjson : Bool = false, endpoint : String? = nil, caller_path : String = __FILE__, retry : Bool = true, &)
          target, request_headers, wire_body, request_timeout, ignore, send_body = prepare_request(method, path, params, body, headers, opaque_id, ndjson)

          instrument(endpoint || endpoint_name(caller_path), method.to_s, target, send_body) do |event|
            delivery = delivery_for(method.to_s, retry)
            retries = 0
            yielded = false
            loop do
              from_block = false
              retrying = false
              begin
                result = exchange_stream(event, method.to_s, target, request_headers, wire_body, request_timeout, delivery) do |response|
                  if retries < config.max_retries && retry_status?(response.status_code, ignore, delivery)
                    retrying = true
                    skip_body(response)
                    next nil
                  end

                  record_response(event, response)
                  verify_product(response)
                  log_warnings(Response.parse_warnings(response.headers.get?("Warning")))

                  if response.status_code >= 400
                    error_body = response.body_io?.try { |io| Elasticsearch::Transport::LimitedBody.read_all(io, config.max_response_size) }
                    error = HTTP::Client::Response.new(response.status, error_body, response.headers)
                    trace_body("response", event.path, error.body?)
                    raise_on_error(Client.parse_response(error, method), ignore)
                    nil
                  else
                    yielded = true
                    begin
                      yield response
                    rescue ex
                      from_block = true
                      raise ex
                    end
                  end
                end
                break result unless retrying
              rescue e : IO::Error | OpenSSL::SSL::Error
                # The caller's own exceptions pass through untouched
                raise e if from_block
                unless !yielded && retries < config.max_retries && retry_error?(e, delivery)
                  raise transport_error(e)
                end
              end
              event.retries = retries += 1
              # the failed attempt's connection has been released by now
              back_off(retries)
            end
          end
        end

        # Path segments of APIs whose bodies can carry credentials. Extend this list whenever
        # a credential-bearing API is added.
        SENSITIVE_SEGMENTS = {"_security", "_inference", "_snapshot", "_reindex", "_watcher",
                              "_connector", "_logstash", "data_source", "reload_secure_settings"}

        ACTIONS_DIR = "#{File.dirname(__DIR__)}/actions/"
        HELPERS_DIR = "#{File.dirname(File.dirname(__DIR__))}/helpers/"

        # Each action has its own file named after its API: `actions/indices/create.cr`
        # is `indices.create`. Returns nil for callers outside this library.
        private def endpoint_name(caller_path : String) : String?
          {ACTIONS_DIR, HELPERS_DIR}.each do |dir|
            return caller_path.lchop(dir).rchop(".cr").tr("/", ".") if caller_path.starts_with?(dir)
          end
          nil
        end

        # Emits the log lines and `:instrumentation` hooks around one request.
        private def instrument(endpoint : String?, method : String, target : String, body : String?, &)
          event = Elasticsearch::RequestEvent.new(endpoint, method, target.partition('?')[0])
          hook = @settings[:instrumentation]?.as?(Elasticsearch::Instrumentation)
          trace_body("request", event.path, body)
          run_hook(hook, "before_request", &.before_request(event))
          started = monotonic_now
          begin
            yield event
          rescue ex
            # A HEAD 404 is the normal "does not exist" answer of the `exists` APIs
            event.error = ex unless method == "HEAD" && ex.is_a?(Elasticsearch::NotFoundError)
            raise ex
          ensure
            duration = event.duration = monotonic_now - started
            Elasticsearch::Log.debug do
              outcome = event.status || event.error.try(&.class)
              "#{method} #{event.path} #{outcome} #{duration.total_milliseconds.round(1)}ms"
            end
            run_hook(hook, "after_request", &.after_request(event))
          end
        end

        # Time.monotonic is deprecated since Crystal 1.19 in favour of Time.instant.
        private def monotonic_now
          {% if compare_versions(Crystal::VERSION, "1.19.0") >= 0 %}
            Time.instant
          {% else %}
            Time.monotonic
          {% end %}
        end

        private def run_hook(hook : Elasticsearch::Instrumentation?, name : String, &)
          yield hook if hook
        rescue ex
          Elasticsearch::Log.warn { "Instrumentation hook failed: #{hook.class}##{name} raised #{ex.class}" }
        end

        # Bodies are only logged at `trace`. Headers are never logged.
        private def trace_body(kind : String, path : String, body : String?) : Nil
          return if body.nil? || body.empty?
          Elasticsearch::Log.trace do
            sensitive = path.split('/').any? { |segment| SENSITIVE_SEGMENTS.includes?(segment) }
            text = if sensitive
                     "[REDACTED]"
                   elsif body.valid_encoding?
                     body
                   else
                     "[#{body.bytesize} bytes]"
                   end
            "#{kind} body: #{text}"
          end
        end

        # Runs before a connection is opened. The caller percent-encodes the path.
        private def check_target(target : String) : Nil
          if target.each_byte.any? { |byte| byte <= 0x20 || byte == 0x7F }
            raise ArgumentError.new("Request path must not have whitespace or control characters; percent-encode them")
          end
          # The target is not quoted: it can be long and hold ids or search terms
          if (limit = config.max_path_length) && target.bytesize > limit
            raise ArgumentError.new("Request path and query string are #{target.bytesize} bytes, more than :max_path_length (#{limit}); " \
                                    "Elasticsearch limits the request line with http.max_initial_line_length (4kb by default)")
          end
        end

        # Raises `ArgumentError` for a per-request `Authorization` header when the client
        # has credentials of its own, which would otherwise replace it.
        private def refuse_conflicting_authorization(headers : Hash(String, String)) : Nil
          return unless authorization_header?(headers)
          return unless @settings[:token_provider]? || config.authorization_header
          raise ArgumentError.new("The client has credentials, so a request cannot carry its own Authorization header; use a client without credentials")
        end

        # The configured credentials, basic auth included, win over any `Authorization`
        # header of the client `:headers`. A `:token_provider` is asked on every call, so call this
        # once per request, before anything is sent: its errors are raised here.
        private def apply_authorization(headers : HTTP::Headers) : Nil
          if provider = @settings[:token_provider]?.as?(Elasticsearch::TokenProvider)
            headers["Authorization"] = Elasticsearch::API::Auth.bearer_header(provider)
          elsif auth = config.authorization_header
            headers["Authorization"] = auth
          end
        end

        # With a path in `:url`, a `.` or `..` segment could lead outside it. Segments
        # are checked percent-decoded. The message does not quote the request path.
        private def refuse_dot_segments(url : String) : Nil
          path = URI.decode(url.partition('?')[0])
          if path.split(/[\/\\]/).any? { |segment| segment == "." || segment == ".." }
            raise ArgumentError.new("Request path must not have a \".\" or \"..\" segment when `:url` has a path")
          end
        end

        # Builds what both forms of `perform_request` send.
        private def prepare_request(method, path, params, body, headers : Hash(String, String)?, opaque_id : String?, ndjson : Bool)
          query_params = {} of String => String | Array(String)
          # set by `with_options(ignore:)`; an `:ignore` argument below replaces it
          ignore = @settings[:default_ignore]?.as?(Array(Int32)) || [] of Int32
          request_timeout = nil.as(Float64?)
          params.each do |k, v|
            # :request_timeout is a client side option, never a query parameter
            if k.to_s == "request_timeout"
              request_timeout = seconds(v)
              next
            end
            # client side option, never sent to Elasticsearch
            if k.to_s == "ignore"
              ignore = parse_ignore(v)
              next
            end
            # :opaque_id is a header, never a query parameter
            if k.to_s == "opaque_id"
              opaque_id ||= v.to_s
              next
            end
            # :body is sent as the request body, never in the query string
            next if k.to_s == "body"
            # Path-only arguments (index, type, id, ...) are never query params on POST or PUT
            next if (method == "POST" || method == "PUT") && Constants::POST_PATH_ONLY_PARAMS.includes?(k.to_s)
            query_params[k.to_s] = Client.query_value(k.to_s, v)
          end

          opaque_id ||= @settings[:opaque_id]?.try(&.to_s)

          # A String body is already serialised (JSON, NDJSON or form data) and is sent as is
          post_data = body.is_a?(String) || body.nil? ? body : body.to_json

          # The body actually sent: never on HEAD; on GET and DELETE only a non-empty one.
          # An empty `{}` (the default) is dropped there, as e.g. `GET /` rejects any body.
          send_body = case method
                      when "HEAD"          then nil
                      when "GET", "DELETE" then post_data == "{}" || post_data == "" ? nil : post_data
                      else                      post_data
                      end
          has_body = !send_body.nil?
          refuse_conflicting_authorization(headers) if headers
          request_headers = build_headers(headers, opaque_id, has_body: has_body, ndjson: ndjson)
          url = Client.build_url(path, query_params)
          prefix = config.path_prefix
          refuse_dot_segments(url) unless prefix.empty?
          # A leading slash in `path` must not double the one after the prefix
          target = prefix.empty? ? "/#{url}" : "#{prefix}/#{url.lstrip('/')}"

          apply_authorization(request_headers)

          wire_body = send_body
          config.check_authorization_scheme(headers) if headers
          check_target(target)
          # A caller that set Content-Encoding has encoded the body already
          if compression? && send_body && !send_body.empty? && !request_headers.has_key?("Content-Encoding")
            request_headers["Content-Encoding"] = "gzip"
            wire_body = compress_body(send_body)
          end

          {target, request_headers, wire_body, request_timeout, ignore, send_body}
        end

        # The `:compression` setting: gzip request bodies. When unset or nil it is false,
        # or true with `:server_mode => :serverless`. Raises `ArgumentError` unless it
        # is true, false, "true", "false" or nil.
        #
        # Responses need no handling here. No `Accept-Encoding` header is set on purpose:
        # `HTTP::Client` then sends `gzip, deflate` itself and decompresses the response,
        # whether or not `:compression` is enabled. It stops decompressing when the
        # header is set explicitly.
        private def compression? : Bool
          case value = @settings[:compression]?
          when true, "true"   then true
          when false, "false" then false
          when nil            then config.serverless?
          else
            raise ArgumentError.new(":compression must be true or false, got #{value.inspect}")
          end
        end

        private def compress_body(body : String) : Bytes
          io = IO::Memory.new
          level = config.compression_level || Compress::Gzip::DEFAULT_COMPRESSION
          Compress::Gzip::Writer.open(io, level, &.write(body.to_slice))
          io.to_slice
        end

        private def log_warnings(warnings : Array(String))
          warnings.each { |w| Elasticsearch::Log.warn { "Elasticsearch deprecation warning: #{w}" } }
        end

        # Maps a socket or TLS failure to the error the caller sees.
        private def transport_error(e : Exception) : Exception
          case e
          when IO::TimeoutError then Elasticsearch::ConnectionTimeout.new(e.message, e)
          when IO::Error        then Elasticsearch::ConnectionError.new(e.message, e)
          else
            # Only handshake failures of a pinned connection are rewritten.
            return e unless config.ca_fingerprint && e.message.try(&.starts_with?("SSL_connect"))
            Elasticsearch::ConnectionError.new("TLS handshake failed with :ca_fingerprint set. Check that it is the SHA-256 " \
                                               "fingerprint of the server certificate or of the CA that issued it, and that a " \
                                               "certificate issued by that CA is unexpired and matches the host, " \
                                               "or the server rejected the client certificate (:client_cert) (#{e.message})", e)
          end
        end

        # Raises a typed Elasticsearch::ApiError for 4xx/5xx responses,
        # unless the status is listed in `ignore`.
        def raise_on_error(response, ignore = [] of Int32)
          status = response.status
          return if status < 400 || ignore.includes?(status)

          body = response.body
          error_type = nil
          reason = nil
          if body.is_a?(JSON::Any) && (error = body["error"]?)
            if error.as_h?
              error_type = error["type"]?.try &.as_s?
              # OpenAI-style errors of the inference APIs have `message` instead
              reason = error["reason"]?.try(&.as_s?) || error["message"]?.try(&.as_s?)
            else
              reason = error.as_s?
            end
          end

          case status
          when 400 then raise Elasticsearch::BadRequestError.new(status, body, error_type, reason)
          when 401 then raise Elasticsearch::AuthenticationError.new(status, body, error_type, reason)
          when 403 then raise Elasticsearch::AuthorizationError.new(status, body, error_type, reason)
          when 404 then raise Elasticsearch::NotFoundError.new(status, body, error_type, reason)
          when 409 then raise Elasticsearch::ConflictError.new(status, body, error_type, reason)
          else          raise Elasticsearch::ApiError.new(status, body, error_type, reason)
          end
        end

        # Normalizes the `ignore` option (404, "404", [404, 409]) to a list of statuses.
        def parse_ignore(value) : Array(Int32)
          case value
          when Int    then [value.to_i]
          when String then value.split(',').compact_map(&.strip.to_i?)
          when Array  then value.flat_map { |v| parse_ignore(v) }
          else             [] of Int32
          end
        end

        # Checks `X-Elastic-Product` on the first successful response. Enabled when
        # `:compatibility_version` is set, or with `:verify_product => 1`; disable
        # with `:verify_product => 0`.
        private def verify_product(result : HTTP::Client::Response)
          return if @product_verified || !(200..299).includes?(result.status_code)

          setting = @settings[:verify_product]?
          enabled = setting.nil? ? !@settings[:compatibility_version]?.nil? : !{0, "0", "false"}.includes?(setting)

          if enabled && result.headers["X-Elastic-Product"]? != "Elasticsearch"
            raise Elasticsearch::UnsupportedProductError.new
          end

          @product_verified = true
        end

        # Methods that are safe to replay after a broken pooled connection.
        IDEMPOTENT_METHODS = ["GET", "HEAD", "PUT", "DELETE"]

        private def delivery_for(method : String, retry : Bool) : Elasticsearch::Transport::Delivery
          Elasticsearch::Transport::Delivery.new(retry && IDEMPOTENT_METHODS.includes?(method), once: !retry)
        end

        # `exchange`, repeated on the next node while the failure is one to retry and
        # `:max_retries` is not used up.
        private def exchange_with_retries(event : Elasticsearch::RequestEvent, method : String, target : String, headers, body, request_timeout : Float64?, ignore : Array(Int32), delivery) : HTTP::Client::Response
          retries = 0
          loop do
            begin
              response = exchange(event, method, target, headers, body, request_timeout, delivery)
              return response unless retries < config.max_retries && retry_status?(response.status_code, ignore, delivery)
            rescue ex : IO::Error | OpenSSL::SSL::Error
              raise ex unless retries < config.max_retries && retry_error?(ex, delivery)
            end
            event.retries = retries += 1
            back_off(retries)
          end
        end

        private def back_off(retry : Int32) : Nil
          if delay = config.retry_delay(retry)
            sleep delay
          end
        end

        private def retry_status?(status : Int32, ignore : Array(Int32), delivery) : Bool
          delivery.replayable? && config.retry_on_status.includes?(status) && !ignore.includes?(status)
        end

        # A request that is not replayable (a POST, or one that opted out) is only sent
        # again when it never left: no connection could be opened.
        private def retry_error?(error : Exception, delivery) : Bool
          return false if error.is_a?(IO::TimeoutError) && !config.retry_on_timeout?
          return false if proxy_authentication_failure?(error)
          delivery.replayable? || delivery.unsent?
        end

        private def proxy_authentication_failure?(error : Exception) : Bool
          error.is_a?(Elasticsearch::Transport::ProxyError) && error.authentication_required?
        end

        # Reads away the body of a response that is retried, so that its connection can
        # be reused. When that fails the connection is discarded and the retry goes on.
        private def skip_body(response : HTTP::Client::Response) : Nil
          response.body_io?.try { |io| Elasticsearch::Transport::LimitedBody.skip_all(io, config.max_response_size) }
        rescue Elasticsearch::ConnectionError
        end

        # Records on `event` the status of the final response and who sent it.
        private def record_response(event : Elasticsearch::RequestEvent, response : HTTP::Client::Response) : Nil
          event.status = response.status_code
          headers = response.headers
          event.cluster_name = headers["X-Found-Handling-Cluster"]?.presence || headers["Elastic-Cluster-Name"]?.presence
          event.node_name = headers["X-Found-Handling-Instance"]?.presence
        end

        # The node for the next attempt, recorded on `event`.
        private def next_node_for(event : Elasticsearch::RequestEvent, nodes : Elasticsearch::Transport::NodePool) : Elasticsearch::Transport::NodePool::Node
          node = nodes.next_node
          event.host = node.pool.host
          event.port = node.pool.port
          node
        end

        # Runs one request on the next node, which is marked dead when it fails with
        # a connection error or a timeout, and live when it answers.
        private def exchange(event : Elasticsearch::RequestEvent, method : String, target : String, headers, body, request_timeout : Float64?, delivery) : HTTP::Client::Response
          nodes = node_pool
          node = next_node_for(event, nodes)
          response = begin
            exchange_on(node.pool, method, target, headers, body, request_timeout, delivery)
          rescue ex : IO::Error | OpenSSL::SSL::Error
            nodes.mark_dead(node)
            raise ex
          end
          nodes.mark_alive(node)
          response
        end

        # Runs one request on a pooled connection. A reused connection that turns
        # out to be broken (e.g. closed by the server while idle) is discarded and
        # a replayable request is resent on a new socket, at most once per call
        # and not counted in `:max_retries`. Timeouts are raised as `IO::TimeoutError`
        # without this resend. The lease is always
        # released: checked in after success, discarded on any exception.
        #
        # A per-request `:request_timeout` runs on its own connection instead: the
        # socket only picks its timeouts up when it is opened, so the override would
        # not apply to a reused pooled connection, and a pooled one must not keep it.
        # That connection is opened with the timeout and always closed afterwards.
        private def exchange_on(connections, method : String, target : String, headers, body, request_timeout : Float64?, delivery) : HTTP::Client::Response
          if request_timeout
            client = connections.new_client(request_timeout)
            begin
              client.start_request(delivery.once?)
              return client.exec(method, target, headers, body)
            rescue ex
              delivery.unsent = client.unsent?
              raise ex
            ensure
              client.close
            end
          end

          lease = connections.checkout
          begin
            response = attempt(connections, lease, method, target, headers, body, delivery)
          rescue ex : IO::Error
            raise ex if ex.is_a?(IO::TimeoutError) || proxy_authentication_failure?(ex) || lease.fresh || delivery.replayed? || !delivery.replayable?
            delivery.replayed = true
            lease = connections.checkout
            # Other idle sockets may be just as stale, so reconnect
            lease.client.close
            response = attempt(connections, lease, method, target, headers, body, delivery)
          end
          connections.checkin(lease)
          response
        end

        # Performs the request on the lease; on any exception the lease is
        # discarded (never leaked) and the exception re-raised.
        private def attempt(connections, lease, method, target, headers, body, delivery)
          lease.client.start_request(delivery.once?)
          lease.client.exec(method, target, headers, body)
        rescue ex
          delivery.unsent = lease.client.unsent?
          connections.discard(lease)
          raise ex
        end

        # Streaming counterpart of `exchange`. The node is judged on whether it answered
        # and whether reading the body failed, never on errors of the caller's block.
        private def exchange_stream(event : Elasticsearch::RequestEvent, method : String, target : String, headers, body, request_timeout : Float64?, delivery, &)
          nodes = node_pool
          node = next_node_for(event, nodes)
          answered = false
          stream = nil.as(Elasticsearch::Transport::StreamBody?)
          begin
            stream_on(node.pool, method, target, headers, body, request_timeout, delivery) do |response, response_stream|
              answered = true
              stream = response_stream
              yield response
            end
          rescue ex : IO::Error | OpenSSL::SSL::Error
            nodes.mark_dead(node) unless answered
            raise ex
          ensure
            if answered
              stream.try(&.failed?) ? nodes.mark_dead(node) : nodes.mark_alive(node)
            end
          end
        end

        # The request behind `exchange_stream`, with the same timeout and retry rules
        # as `exchange_on`. A request is never retried once the response has been yielded.
        private def stream_on(connections, method : String, target : String, headers, body, request_timeout : Float64?, delivery, &)
          if request_timeout
            client = connections.new_client(request_timeout)
            begin
              client.start_request(delivery.once?)
              return client.exec(method, target, headers, body) do |response|
                stream = response.body_io?.try { |io| Elasticsearch::Transport::StreamBody.new(io) }
                begin
                  yield streaming_response(response, stream), stream
                ensure
                  stream.try &.close
                end
              end
            rescue ex
              delivery.unsent = client.unsent?
              raise ex
            ensure
              client.close
            end
          end

          resending = false
          loop do
            lease = connections.checkout
            # Other idle sockets may be just as stale, so reconnect
            lease.client.close if resending
            started = false
            stream = nil
            failure = nil
            begin
              lease.client.start_request(delivery.once?)
              result = lease.client.exec(method, target, headers, body) do |response|
                started = true
                stream = response.body_io?.try { |io| Elasticsearch::Transport::StreamBody.new(io) }
                begin
                  yield streaming_response(response, stream), stream
                rescue ex
                  failure = ex
                  nil
                end
              end
              # Raised out here: an exception leaving the block given to `exec` makes
              # the stdlib (1.21+) replay a request sent on a reused connection.
              failure.try { |e| raise e }
              return result
            rescue ex : IO::Error
              delivery.unsent = lease.client.unsent?
              raise ex if started || delivery.replayed? || lease.fresh || !delivery.replayable?
              raise ex if ex.is_a?(IO::TimeoutError) || proxy_authentication_failure?(ex)
              delivery.replayed = resending = true
            rescue ex : OpenSSL::SSL::Error
              delivery.unsent = lease.client.unsent?
              raise ex
            ensure
              # Also runs on `break` or `return` from the caller's block. Unread bytes
              # would corrupt the next response, so such a connection is not reused.
              if started && (stream.nil? || stream.consumed?)
                connections.checkin(lease)
              else
                connections.discard(lease)
              end
              stream.try &.close
            end
          end
        end

        private def streaming_response(response : HTTP::Client::Response, stream : IO?) : HTTP::Client::Response
          HTTP::Client::Response.new(response.status, headers: response.headers,
            status_message: response.status_message, version: response.version, body_io: stream)
        end
      end
    end
  end
end
