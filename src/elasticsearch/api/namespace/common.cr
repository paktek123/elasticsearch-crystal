require "http/client"
require "json"
require "../auth"
require "../version"

module Elasticsearch
  Log = ::Log.for("elasticsearch")

  module API
    module Common
      module Actions; end

      module Constants
        DEFAULT_SERIALIZER = JSON

        COMMON_PARAMS = [
          :ignore,            # Client specific parameters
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

      alias Settings = Hash(Symbol, String | Int32 | Bool | Hash(String, String))

      class Client
        # Accepts any settings hash literal, e.g. `{:host => "localhost", :port => 9200}`.
        def initialize(settings : Hash)
          @settings = Settings.new
          settings.each { |k, v| @settings[k] = v }
          Elasticsearch::API::Auth.validate!(@settings)
          @base_url = Elasticsearch::API::Auth.base_url(@settings)
          @authorization = Elasticsearch::API::Auth.authorization_header(@settings)
        end

        # Never prints credentials (:api_key, :bearer_token).
        def inspect(io : IO) : Nil
          io << "#<" << self.class.name << " settings=" << Elasticsearch::API::Auth.redact(@settings).inspect << ">"
        end

        def to_s(io : IO) : Nil
          inspect(io)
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
        # connect and read. `opaque_id` is sent as `X-Opaque-Id` on every request. `api_key` is
        # sent as `Authorization: ApiKey ...` and replaces any client-level credentials. Over
        # plain `http`, `api_key` and an `Authorization` entry in `headers` are refused unless the
        # client was built with `:allow_insecure_auth => true`.
        def with_options(headers : Hash(String, String)? = nil, request_timeout : (Number | Time::Span)? = nil, opaque_id : String? = nil, api_key : String? = nil)
          child_settings = Settings.new
          @settings.each { |k, v| child_settings[k] = v }

          if headers
            if headers.keys.any? { |name| name.downcase == "authorization" } && Elasticsearch::API::Auth.scheme(@settings) == "http" && @settings[:allow_insecure_auth]? != true
              raise ArgumentError.new("Refusing to send an Authorization header over plain http; use :scheme => \"https\" or set :allow_insecure_auth => true")
            end
            merged = {} of String => String
            existing = @settings[:headers]?
            existing.as(Hash(String, String)).each { |k, v| merged[k] = v } if existing
            headers.each { |k, v| merged[k] = v }
            child_settings[:headers] = merged
          elsif existing = @settings[:headers]?
            # Never share the parent's headers Hash with the child.
            copy = {} of String => String
            existing.as(Hash(String, String)).each { |k, v| copy[k] = v }
            child_settings[:headers] = copy
          end

          if api_key
            # Replaces any client-level credentials; the https/allow_insecure_auth
            # policy is enforced by Auth.validate! when the child is built.
            # Keep the parent's effective scheme: adding a credential must not silently switch to https.
            child_settings[:scheme] = Elasticsearch::API::Auth.scheme(@settings) unless child_settings[:scheme]? || child_settings[:cloud_id]?
            child_settings.delete(:api_key_id)
            child_settings.delete(:bearer_token)
            child_settings[:api_key] = api_key
          end

          case request_timeout
          when Time::Span then child_settings[:request_timeout] = Math.max(1, request_timeout.total_seconds.ceil.to_i)
          when Number     then child_settings[:request_timeout] = Math.max(1, request_timeout.ceil.to_i)
          end
          child_settings[:opaque_id] = opaque_id if opaque_id

          child = self.dup
          child.apply_child_settings(child_settings)
          child
        end

        protected def apply_child_settings(settings : Settings) : Nil
          Elasticsearch::API::Auth.validate!(settings)
          @settings = settings
          @base_url = Elasticsearch::API::Auth.base_url(settings)
          @authorization = Elasticsearch::API::Auth.authorization_header(settings)
          reset_namespaces
        end

        # Overridden by the top-level client to drop memoized namespace clients.
        protected def reset_namespaces : Nil
        end

        # Sends the HTTP request. The `:request_timeout` setting (seconds) limits connect and read.
        private def execute(method : String, endpoint : String, headers : HTTP::Headers, body : String?) : HTTP::Client::Response
          uri = URI.parse(endpoint)
          http = HTTP::Client.new(uri)
          if timeout = @settings[:request_timeout]?
            http.connect_timeout = timeout.as(Int32).seconds
            http.read_timeout = timeout.as(Int32).seconds
          end
          begin
            http.exec(method, uri.request_target, headers, body)
          ensure
            http.close
          end
        end

        # Builds the headers for one request: defaults, then the client `:headers`
        # setting, then the per-request `headers` (later ones win, case-insensitively).
        # Raises ArgumentError when a header name or value contains CR or LF.
        def build_headers(headers : Hash(String, String)? = nil, opaque_id : String? = nil) : HTTP::Headers
          result = HTTP::Headers.new
          result["Content-Type"] = "application/json"
          if authorization = @authorization
            result["Authorization"] = authorization
          end
          result["User-Agent"] = "elasticsearch-crystal/#{::VERSION} (Crystal #{Crystal::VERSION})"
          if @settings[:enable_meta_header]? != false
            result["x-elastic-client-meta"] = "es=#{::VERSION},cr=#{Crystal::VERSION},t=#{::VERSION}"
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

        def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil)
          # normalize params to string
          new_params = {} of String => String
          params.each do |k, v|
            # :opaque_id is a header, never a query parameter
            if k.to_s == "opaque_id"
              opaque_id ||= v.to_s
              next
            end
            # :body is sent as the request body, never in the query string
            next if k.to_s == "body"
            # On POST and PUT, query params are sent; keep path-only arguments out of them
            next if (method == "POST" || method == "PUT") && Constants::POST_PATH_ONLY_PARAMS.includes?(k.to_s)
            if !!v == v
              new_params[k.to_s] = ""
            else
              new_params[k.to_s] = v.to_s
            end
          end

          final_params = HTTP::Params.encode(new_params)
          opaque_id ||= @settings[:opaque_id]?.try(&.to_s)
          request_headers = build_headers(headers, opaque_id)

          if !body.nil?
            post_data = body.to_json
          else
            post_data = nil
          end

          if method == "GET"
            endpoint = "#{@base_url}/#{path}?#{final_params}"
            response = execute("GET", endpoint, request_headers, post_data)
          elsif method == "POST"
            endpoint = "#{@base_url}/#{path}"
            endpoint += "?#{final_params}" if !final_params.empty?
            response = execute("POST", endpoint, request_headers, post_data)
          elsif method == "PUT"
            endpoint = "#{@base_url}/#{path}#{final_params.empty? ? "" : "?" + final_params}"
            response = execute("PUT", endpoint, request_headers, post_data)
          elsif method == "DELETE"
            endpoint = "#{@base_url}/#{path}?#{final_params}"
            # Only forward a body on DELETE when there is one (an empty `{}` is dropped,
            # so existing DELETE actions keep sending body-less requests).
            delete_body = (post_data.nil? || post_data == "{}") ? nil : post_data
            response = execute("DELETE", endpoint, request_headers, delete_body)
          elsif method == "HEAD"
            endpoint = "#{@base_url}/#{path}"
            response = execute("HEAD", endpoint, request_headers, nil)
          end

          result = response.as(HTTP::Client::Response)

          content_type = result.headers["Content-Type"]?
          if content_type && content_type.includes?("application/json") && method != "HEAD"
            final_response = Response.new result.status_code, JSON.parse(result.body), result.headers
          else
            final_response = Response.new result.status_code, result.body.as(String), result.headers
          end

          final_response.warnings.each { |w| Elasticsearch::Log.warn { "Elasticsearch deprecation warning: #{w}" } }

          final_response
        end
      end
    end
  end
end
