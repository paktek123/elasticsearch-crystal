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

        # Normalizes params to a URL-encoded query string. Booleans become
        # "true"/"false"; nil becomes an empty value.
        def self.build_query(params) : String
          new_params = {} of String => String
          params.each do |k, v|
            new_params[k.to_s] = v.to_s
          end

          HTTP::Params.encode(new_params)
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
          if content_type && (content_type.includes?("application/json") || content_type.includes?("+json")) && method != "HEAD" && !body.strip.empty?
            Response.new result.status_code, JSON.parse(body), result.headers
          else
            Response.new result.status_code, body, result.headers
          end
        end

        def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil)
          # :opaque_id is a header, never a query parameter
          query_params = {} of String => String
          params.each do |k, v|
            if k.to_s == "opaque_id"
              opaque_id ||= v.to_s
              next
            end
            # :body is sent as the request body, never in the query string
            next if k.to_s == "body"
            # Keep path-only arguments out of POST query params
            next if method == "POST" && Constants::POST_PATH_ONLY_PARAMS.includes?(k.to_s)
            query_params[k.to_s] = v.to_s
            # On POST and PUT, query params are sent; keep path-only arguments out of them
            next if (method == "POST" || method == "PUT") && Constants::POST_PATH_ONLY_PARAMS.includes?(k.to_s)
            if !!v == v
              new_params[k.to_s] = ""
            else
              new_params[k.to_s] = v.to_s
            end
          end

          request_headers = build_headers(headers, opaque_id)
          post_data = body.nil? ? nil : body.to_json
          url = "http://#{@settings[:host]}:#{@settings[:port]}/#{Client.build_url(path, query_params)}"

          # HEAD never sends a body; DELETE only sends one when there is one (an empty
          # `{}` is dropped, so existing DELETE actions keep sending body-less requests).
          send_body = case method
                      when "HEAD"   then nil
                      when "DELETE" then (post_data.nil? || post_data == "{}") ? nil : post_data
                      else               post_data
                      end
          response = HTTP::Client.exec(method, url, headers: request_headers, body: send_body)

          final_response = Client.parse_response(response, method)

          if !body.nil?
            post_data = body.to_json
          else
            post_data = nil
          end

          if method == "GET"
            endpoint = "#{@base_url}/#{path}?#{final_params}"
            response = HTTP::Client.get(endpoint, body: post_data, headers: request_headers)
          elsif method == "POST"
            endpoint = "#{@base_url}/#{path}"
            endpoint += "?#{final_params}" if !final_params.empty?
            response = HTTP::Client.post(url: endpoint, body: post_data, headers: request_headers)
          elsif method == "PUT"
            endpoint = "http://#{@settings[:host]}:#{@settings[:port]}/#{path}#{final_params.empty? ? "" : "?" + final_params}"
            response = HTTP::Client.put(url: endpoint, body: post_data, headers: request_headers)
          elsif method == "DELETE"
            endpoint = "#{@base_url}/#{path}?#{final_params}"
            # Only forward a body on DELETE when there is one (an empty `{}` is dropped,
            # so existing DELETE actions keep sending body-less requests).
            delete_body = (post_data.nil? || post_data == "{}") ? nil : post_data
            response = HTTP::Client.delete(url: endpoint, body: delete_body, headers: request_headers)
          elsif method == "HEAD"
            endpoint = "#{@base_url}/#{path}"
            response = HTTP::Client.head(url: endpoint, headers: request_headers)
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
