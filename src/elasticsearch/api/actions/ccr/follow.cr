module Elasticsearch
  module API
    module CCR
      module Actions
        # Create a follower index that replicates a leader index
        #
        # @option arguments [String] :index The follower index name (*Required*)
        # @option arguments [Hash] :body The leader index and remote cluster to follow (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Number,String] :wait_for_active_shards The number of shard copies to wait for
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ccr-put-follow.html
        #
        def follow(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index) || arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'index' or 'body' missing")
          end
          valid_params = [:master_timeout, :wait_for_active_shards]

          index = arguments.delete(:index)
          raise ArgumentError.new("Argument 'index' must be a single index name") unless index.is_a?(String)
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify(Utils.__single_name(index, "index"), "_ccr", "follow")
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
