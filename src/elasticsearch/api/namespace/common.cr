require "http/client"
require "json"
require "../version"
require "./config"

module Elasticsearch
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

        HTTP_GET          = "GET"
        HTTP_HEAD         = "HEAD"
        HTTP_POST         = "POST"
        HTTP_PUT          = "PUT"
        HTTP_DELETE       = "DELETE"
        UNDERSCORE_SEARCH = "_search"
        UNDERSCORE_ALL    = "_all"
      end

      class Response
        getter :status, :body, :headers

        def initialize(@status : Int32, @body : String, @headers : HTTP::Headers)
        end
      end

      class JsonResponse
        getter :status, :body, :headers

        def initialize(@status : Int32, @body : JSON::Any, @headers : HTTP::Headers)
        end
      end

      alias Settings = Hash(Symbol, String | Int32 | Bool | Hash(String, String))

      class Client
        @settings : Settings
        @config : Config

        # Accepts any settings hash literal, e.g. `{:host => "localhost", :port => 9200}`.
        def initialize(settings : Hash(Symbol, _))
          @settings = Config.normalize(settings)
          # Built eagerly so invalid settings fail at construction time
          @config = Config.new(@settings)
        end

        # Connection configuration derived from the settings
        getter config : Config

        # Never print the settings hash, it may contain credentials
        def inspect(io : IO) : Nil
          io << "#<" << self.class.name << " " << config.base_url << ">"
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
            if !!v == v
              new_params[k.to_s] = ""
            else
              new_params[k.to_s] = v.to_s
            end
          end

          final_params = HTTP::Params.encode(new_params)
          request_headers = build_headers(headers, opaque_id)

          if !body.nil?
            post_data = body.to_json
          else
            post_data = nil
          end

          # GET and DELETE carry the params in the query string
          target = "/#{path}"
          target += "?#{final_params}" if method == "GET" || method == "DELETE"

          if auth = config.authorization_header
            request_headers["Authorization"] = auth
          end

          # Only GET, POST and PUT send a body
          request_body = (method == "GET" || method == "POST" || method == "PUT") ? post_data : nil

          http = HTTP::Client.new(config.host, config.port, tls: config.tls_context)
          begin
            result = http.exec(method, target, headers: request_headers, body: request_body)
          ensure
            http.close
          end

          if result.headers["Content-Type"].includes?("application/json") && method != "HEAD"
            final_response = JsonResponse.new result.status_code, JSON.parse(result.body), result.headers
          else
            final_response = Response.new result.status_code, result.body.as(String), result.headers
          end

          final_response
        end
      end
    end
  end
end
