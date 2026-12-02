require "http/client"
require "json"
require "../../transport/pool"

module Elasticsearch
  module API
    module Common
      module Actions; end

      module Constants
        DEFAULT_SERIALIZER = JSON
  
        COMMON_PARAMS = [
          :ignore,                        # Client specific parameters
          :request_timeout,               # Client specific: per request timeout in seconds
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
        end

        # Closes all pooled connections. The client can not be used afterwards.
        def close : Nil
          @pool.try &.close
        end

        # Lazily built pool of persistent connections, see `:pool_size`,
        # `:connect_timeout` and `:request_timeout` settings.
        def pool : Elasticsearch::Transport::Pool
          @pool ||= Elasticsearch::Transport::Pool.new(
            @settings[:host].to_s,
            @settings[:port].to_s.to_i,
            (@settings[:pool_size]? || 10).to_s.to_i,
            seconds(@settings[:connect_timeout]?),
            seconds(@settings[:request_timeout]?))
        end

        private def seconds(value) : Float64?
          value.try &.to_s.to_f?
        end

        def perform_request(method, path, params={} of String => String, body={} of String => String | Nil) 

          # per request override, a client side option that is not sent to ES
          request_timeout = seconds(params[:request_timeout]?)
          params = params.reject(:request_timeout)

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

          headers = nil
          target = "/#{path}"
          case method
          when "GET"
            target = "#{target}?#{final_params}"
            headers = HTTP::Headers{"Content-Type" => "application/json"}
          when "DELETE"
            target = "#{target}?#{final_params}"
            post_data = nil
          when "HEAD"
            post_data = nil
          end

          response = exchange(method.to_s, target, headers, post_data, request_timeout)

          result = response
         
          if result.headers["Content-Type"].includes?("application/json") && method != "HEAD"
            final_response = JsonResponse.new result.status_code, JSON.parse(result.body), result.headers
          else
            final_response = Response.new result.status_code, result.body.as(String), result.headers
          end
          
          final_response
          
        end

        # Runs one request on a pooled connection. A connection that turns out
        # to be broken (e.g. closed by the server while idle) is discarded and
        # the request retried once on a fresh connection. Timeouts are raised
        # as `IO::TimeoutError` without a retry.
        private def exchange(method : String, target : String, headers, body, request_timeout : Float64?) : HTTP::Client::Response
          lease = pool.checkout
          begin
            response = perform(lease, method, target, headers, body, request_timeout)
          rescue ex : IO::Error
            pool.discard(lease)
            raise ex if ex.is_a?(IO::TimeoutError) || lease.fresh
            lease = pool.checkout
            begin
              response = perform(lease, method, target, headers, body, request_timeout)
            rescue ex2 : IO::Error
              pool.discard(lease)
              raise ex2
            end
          end
          # a one-off timeout must not leak into later requests on this socket
          if request_timeout && pool.request_timeout.nil?
            pool.discard(lease)
          else
            pool.checkin(lease)
          end
          response
        end

        private def perform(lease, method, target, headers, body, request_timeout : Float64?)
          client = lease.client
          if t = request_timeout || pool.request_timeout
            client.read_timeout = t.seconds
            client.write_timeout = t.seconds
          end
          client.exec(method, target, headers, body)
        end
      end
    end
  end
end
