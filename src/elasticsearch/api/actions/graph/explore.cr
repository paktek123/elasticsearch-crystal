module Elasticsearch
  module API
    module Graph
      module Actions
        # Explore the terms and connections in one or more indices (graph exploration).
        # Sent as GET without a `:body`, and as POST with one. Needs a Platinum or trial license.
        #
        # @example
        #
        #     client.graph.explore({:index => "clicks", :body => {
        #       "query"    => {"match" => {"query.raw" => "midi"}},
        #       "vertices" => [{"field" => "product"}],
        #     }})
        #
        # @option arguments [String,Array] :index A comma-separated list of index names (*Required*)
        # @option arguments [Hash] :body The exploration request: query, vertices, connections and controls
        # @option arguments [String] :routing Specific routing value
        # @option arguments [Time] :timeout How long to wait for a response from each shard
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/graph-explore-api.html
        #
        def explore(arguments = {} of Symbol => String)
          arguments = arguments.clone
          index = Utils.__required_path_list(arguments.delete(:index), "index")

          valid_params = [
            :routing,
            :timeout,
          ]

          body = arguments[:body]?
          method = body ? "POST" : "GET"
          path = Utils.__pathify index, "_graph/explore"
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
