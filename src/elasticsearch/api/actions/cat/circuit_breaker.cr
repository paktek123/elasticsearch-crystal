module Elasticsearch
  module API
    module Cat
      module Actions
        # Returns circuit breaker statistics for the nodes (Elasticsearch 9.3+).
        #
        # @example
        #
        #     puts client.cat.circuit_breaker({:v => true})
        #     client.cat.circuit_breaker({:circuit_breaker_patterns => ["parent", "field.*"], :format => "json"})
        #
        # @option arguments [String, Array] :circuit_breaker_patterns Regular expressions to filter the circuit breakers
        # @option arguments [String] :format a short version of the Accept header, e.g. json, yaml
        # @option arguments [List] :h Comma-separated list of column names to display
        # @option arguments [Boolean] :help Return help information
        # @option arguments [Boolean] :v Verbose mode. Display column headers
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [String] :bytes The unit used to display byte values (e.g. b, kb, mb, gb)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        # @option arguments [Boolean] :local Return local information, do not retrieve the state from master node
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-cat-circuit-breaker
        #
        def circuit_breaker(arguments = {} of Symbol => String)
          valid_params = [
            :format,
            :h,
            :help,
            :v,
            :s,
            :bytes,
            :time,
            :local,
            :master_timeout,
          ]
          arguments = arguments.dup
          patterns = arguments.delete(:circuit_breaker_patterns)
          patterns = Utils.__name_list(patterns, "circuit_breaker_patterns") if patterns

          method = "GET"
          path = Utils.__pathify "_cat/circuit_breaker", patterns.to_s
          validated = Utils.__validate_and_extract_params arguments, valid_params
          # A separate hash: writing back would have to match the caller's value type.
          params = {} of Symbol => String
          validated.each { |key, value| params[key] = value.is_a?(Array) ? value.join(",") : value.to_s }
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
