require "http/client"
require "json"
require "../auth"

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
          :field                          # Get field mapping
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

      class Client
        def initialize(@settings : Hash(Symbol, String | Int32))
          Elasticsearch::API::Auth.validate!(@settings)
        end

        def perform_request(method, path, params={} of String => String, body={} of String => String | Nil) 

          # normalize params to string
          new_params = {} of String => String
          params.each do |k,v|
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
           
          base_url = Elasticsearch::API::Auth.base_url(@settings)
          headers = HTTP::Headers{"Content-Type" => "application/json"}
          if authorization = Elasticsearch::API::Auth.authorization_header(@settings)
            headers["Authorization"] = authorization
          end

          if method == "GET"
            endpoint = "#{base_url}/#{path}?#{final_params}"
            response = HTTP::Client.get(endpoint, body: post_data, headers: headers)
          elsif method == "POST"
            endpoint = "#{base_url}/#{path}"
            response = HTTP::Client.post(url: endpoint, body: post_data, headers: headers)
          elsif method == "PUT"
            endpoint = "#{base_url}/#{path}"
            response = HTTP::Client.put(url: endpoint, body: post_data, headers: headers)
          elsif method == "DELETE"
            endpoint = "#{base_url}/#{path}?#{final_params}"
            response = HTTP::Client.delete(url: endpoint, headers: headers)
          elsif method == "HEAD"
            endpoint = "#{base_url}/#{path}"
            response = HTTP::Client.head(url: endpoint, headers: headers)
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
