module Elasticsearch
  module API
    module CCR
      module Actions
        # Convert a follower index into a regular index (it must be paused and closed)
        #
        # @option arguments [String] :index The follower index name (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ccr-post-unfollow.html
        #
        def unfollow(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          valid_params = [:master_timeout]

          index = arguments.delete(:index)
          raise ArgumentError.new("Argument 'index' must be a single index name") unless index.is_a?(String)

          method = "POST"
          path = Utils.__pathify(Utils.__single_name(index, "index"), "_ccr", "unfollow")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
