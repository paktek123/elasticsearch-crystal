require "http/client"
require "json"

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

      # Per-request options (headers, timeout, ignore, opaque id, API key).
      # Immutable by convention: {#merge} always returns a new instance.
      #
      struct RequestOptions
        getter headers : HTTP::Headers
        getter request_timeout : Time::Span?
        getter ignore : Array(Int32)
        getter opaque_id : String?
        getter api_key : String?

        def initialize(@headers = HTTP::Headers.new, @request_timeout = nil, @ignore = [] of Int32, @opaque_id = nil, @api_key = nil)
        end

        # Returns a new set of options where every option set on `other` wins
        # over this one. Headers are merged key by key; neither side is mutated.
        #
        def merge(other : RequestOptions) : RequestOptions
          merged_headers = HTTP::Headers.new
          @headers.each { |k, v| merged_headers[k] = v }
          other.headers.each { |k, v| merged_headers[k] = v }

          RequestOptions.new(
            merged_headers,
            other.request_timeout || @request_timeout,
            other.ignore.empty? ? @ignore.dup : other.ignore.dup,
            other.opaque_id || @opaque_id,
            other.api_key || @api_key
          )
        end

        # Headers to send: custom headers plus the X-Opaque-Id and
        # Authorization (API key) headers derived from the options.
        #
        def request_headers : HTTP::Headers
          result = HTTP::Headers.new
          @headers.each { |k, v| result[k] = v }
          if id = @opaque_id
            result["X-Opaque-Id"] = id
          end
          if key = @api_key
            result["Authorization"] = "ApiKey #{key}"
          end
          result
        end
      end

      class Client
        getter options : RequestOptions

        def initialize(@settings : Hash(Symbol, String | Int32), @options : RequestOptions = RequestOptions.new)
        end

        # Returns a lightweight child client of the same class that shares this
        # client's settings (host/port) and applies the given options to every
        # request, including those made through its namespaces. Child headers
        # are merged over this client's headers; this client is not modified.
        #
        #     child = client.with_options(headers: {"X-Team" => "search"}, request_timeout: 5)
        #     child.indices.create({:index => "test_index"})
        #
        def with_options(headers : Hash(String, String)? = nil, request_timeout : (Number | Time::Span)? = nil, ignore : Array(Int32)? = nil, opaque_id : String? = nil, api_key : String? = nil)
          header_set = HTTP::Headers.new
          headers.try &.each { |k, v| header_set[k] = v }

          timeout = case request_timeout
                    when Time::Span then request_timeout
                    when Number     then request_timeout.seconds
                    end

          child_options = RequestOptions.new(header_set, timeout, ignore || [] of Int32, opaque_id, api_key)
          self.class.new(@settings, @options.merge(child_options))
        end

        # Sends the HTTP request. Isolated so that the transport can be stubbed.
        #
        protected def execute(method : String, endpoint : String, headers : HTTP::Headers, body : String?) : HTTP::Client::Response
          uri = URI.parse(endpoint)
          client = HTTP::Client.new(uri)
          if timeout = @options.request_timeout
            client.connect_timeout = timeout
            client.read_timeout = timeout
          end
          begin
            client.exec(method, uri.request_target, headers, body)
          ensure
            client.close
          end
        end

        def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil)
          # normalize params to string
          new_params = {} of String => String
          params.each do |k, v|
            if !!v == v
              new_params[k.to_s] = ""
            else
              new_params[k.to_s] = v.to_s
            end
          end

          final_params = HTTP::Params.encode(new_params)

          if !body.nil?
            post_data = body.to_json
          else
            post_data = nil
          end

          headers = @options.request_headers
          base = "http://#{@settings[:host]}:#{@settings[:port]}/#{path}"

          if method == "GET"
            headers["Content-Type"] = "application/json" unless headers.has_key?("Content-Type")
            response = execute(method, "#{base}?#{final_params}", headers, post_data)
          elsif method == "POST"
            response = execute(method, base, headers, post_data)
          elsif method == "PUT"
            response = execute(method, base, headers, post_data)
          elsif method == "DELETE"
            response = execute(method, "#{base}?#{final_params}", headers, nil)
          elsif method == "HEAD"
            response = execute(method, base, headers, nil)
          end

          result = response.as(HTTP::Client::Response)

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
