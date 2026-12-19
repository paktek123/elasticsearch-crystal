require "http/client"
require "json"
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
        @product_verified = false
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

        # Builds the headers for one request: defaults, then the client `:headers`
        # setting, then the per-request `headers` (later ones win, case-insensitively).
        # `ndjson: true` makes the default Content-Type `application/x-ndjson`.
        # Raises ArgumentError when a header name or value contains CR or LF.
        #
        # With the `:compatibility_version` setting, `Accept` is the versioned JSON vendor
        # media type and `Content-Type` (only when a body is actually sent, on any method)
        # is the versioned JSON, or NDJSON for `ndjson` requests, vendor media type.
        def build_headers(headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, has_body : Bool = true, ndjson : Bool = false) : HTTP::Headers
          result = HTTP::Headers.new
          compat_version = @settings[:compatibility_version]?
          if compat_version
            kind = ndjson ? "x-ndjson" : "json"
            result["Accept"] = "application/vnd.elasticsearch+json; compatible-with=#{compat_version}"
            result["Content-Type"] = "application/vnd.elasticsearch+#{kind}; compatible-with=#{compat_version}" if has_body
          else
            result["Content-Type"] = ndjson ? "application/x-ndjson" : "application/json"
          end
          result["User-Agent"] = "elasticsearch-crystal/#{::VERSION} (Crystal #{Crystal::VERSION})"
          if @settings[:enable_meta_header]? != false
            result["x-elastic-client-meta"] = "es=#{::VERSION},cr=#{Crystal::VERSION},t=#{::VERSION}"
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

        def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, ndjson : Bool = false)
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

          # msearch passes its NDJSON as a String with `Content-Type: application/x-ndjson`,
          # so the header counts as well as the `ndjson` flag.
          ndjson_body = ndjson || (headers.try { |h| h["Content-Type"]? } == "application/x-ndjson")
          if body.is_a?(String) && ndjson_body
            # NDJSON bodies are already serialized; encoding them again would send a JSON string literal
            post_data = body
          elsif !body.nil?
            post_data = body.to_json
          else
            post_data = nil
          end

          # Whether a body is actually sent: never on HEAD; on DELETE only a non-empty one
          # (an empty `{}` is dropped, so body-less DELETE actions stay body-less).
          has_body = case method
                     when "HEAD"   then false
                     when "DELETE" then !(post_data.nil? || post_data == "{}")
                     else               !post_data.nil?
                     end
          request_headers = build_headers(headers, opaque_id, has_body: has_body, ndjson: ndjson)

          # GET, DELETE and POST carry the params in the query string (no trailing "?" when there are none)
          target = "/#{path}"
          target += "?#{final_params}" if (method == "GET" || method == "DELETE" || method == "POST" || method == "PUT") && !final_params.empty?

          if auth = config.authorization_header
            request_headers["Authorization"] = auth
          end

          # HEAD never sends a body; DELETE only sends one when there is one (an empty
          # `{}` is dropped, so existing DELETE actions keep sending body-less requests).
          request_body = case method
                         when "GET", "POST", "PUT" then post_data
                         when "DELETE"             then (post_data.nil? || post_data == "{}") ? nil : post_data
                         else                           nil
                         end

          http = HTTP::Client.new(config.host, config.port, tls: config.tls_context)
          begin
            result = http.exec(method, target, headers: request_headers, body: request_body)
          ensure
            http.close
          end

          verify_product(result)

          content_type = result.headers["Content-Type"]? || ""
          if (content_type.includes?("application/json") || content_type.includes?("application/vnd.elasticsearch+json")) && method != "HEAD"
            final_response = Response.new result.status_code, JSON.parse(result.body), result.headers
          else
            final_response = Response.new result.status_code, result.body.as(String), result.headers
          end

          final_response.warnings.each { |w| Elasticsearch::Log.warn { "Elasticsearch deprecation warning: #{w}" } }

          final_response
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
      end
    end
  end
end
