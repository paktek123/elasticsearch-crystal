require "http/client"
require "json"

module Elasticsearch
  module API
    module Common
      module Actions; end

      module Constants
        DEFAULT_SERIALIZER = JSON
  
        COMMON_PARAMS = [
          :ignore,                        # Client specific parameters
          :index, :type, :id,             # :index/:type/:id
          :body,                          # Request body
          :node_id,                       # Cluster
          :name,                          # Alias, template, settings, warmer, ...
          :field,                         # Get field mapping
          :meta                           # Client specific: return the full Response instead of the body
        ]
    
        COMMON_QUERY_PARAMS = [
          :ignore,                        # Client specific parameters
          :format,                        # Search, Cat, ...
          :pretty,                        # Pretty-print the response
          :human,                         # Return numeric values in human readable format
          :filter_path                    # Filter the JSON response
        ]
  
        HTTP_GET          = "GET"
        HTTP_HEAD         = "HEAD"
        HTTP_POST         = "POST"
        HTTP_PUT          = "PUT"
        HTTP_DELETE       = "DELETE"
        UNDERSCORE_SEARCH = "_search"
        UNDERSCORE_ALL    = "_all"
      end

      Log = ::Log.for("elasticsearch")

      # Full response of an API call, returned when `:meta => true` is passed.
      class Response
        getter status : Int32
        getter body : JSON::Any | String
        getter headers : HTTP::Headers
        getter warnings : Array(String)

        def initialize(@status : Int32, @body : JSON::Any | String, @headers : HTTP::Headers)
          @warnings = Response.parse_warnings(@headers.get?("Warning"))
        end

        # Extracts the message of each `Warning` header value
        # (`299 Elasticsearch-7.10.0-abc "message" "date"`).
        def self.parse_warnings(values : Array(String)?) : Array(String)
          return [] of String if values.nil?
          values.map do |value|
            if m = value.match(/^\s*\d{3}\s+\S+\s+"((?:[^"\\]|\\.)*)"/)
              m[1].gsub(/\\(.)/, "\\1")
            else
              value
            end
          end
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
            raise "Response body is not JSON"
          end
        end
      end

      alias JsonResponse = Response

      class Client
        def initialize(@settings : Hash(Symbol, String | Int32)) 
        end

        # Returns the full `Response` when `arguments[:meta]` is `true`, otherwise just its body.
        def unwrap_response(response, arguments)
          arguments[:meta]? == true ? response : response.body
        end

        def perform_request(method, path, params={} of String => String, body={} of String => String | Nil) 

          # normalize params to string
          new_params = {} of String => String
          params.each do |k,v|
            next if k.to_s == "meta"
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
           
          if method == "GET"
            endpoint = "http://#{@settings[:host]}:#{@settings[:port]}/#{path}?#{final_params}"
            response = HTTP::Client.get(endpoint, body: post_data, headers: HTTP::Headers{"Content-Type" => "application/json"})
          elsif method == "POST"
            endpoint = "http://#{@settings[:host]}:#{@settings[:port]}/#{path}"
            response = HTTP::Client.post(url: endpoint, body: post_data)
          elsif method == "PUT"
            endpoint = "http://#{@settings[:host]}:#{@settings[:port]}/#{path}"
            response = HTTP::Client.put(url: endpoint, body: post_data)
          elsif method == "DELETE"
            endpoint = "http://#{@settings[:host]}:#{@settings[:port]}/#{path}?#{final_params}"
            response = HTTP::Client.delete(url: endpoint)
          elsif method == "HEAD"
            endpoint = "http://#{@settings[:host]}:#{@settings[:port]}/#{path}"
            response = HTTP::Client.head(url: endpoint)
          end

          result = response.as(HTTP::Client::Response)
         
          content_type = result.headers["Content-Type"]?
          if content_type && content_type.includes?("application/json") && method != "HEAD"
            final_response = Response.new result.status_code, JSON.parse(result.body), result.headers
          else
            final_response = Response.new result.status_code, result.body.as(String), result.headers
          end

          final_response.warnings.each { |w| Log.warn { "Elasticsearch deprecation warning: #{w}" } }

          final_response
          
        end
      end
    end
  end
end
