module Elasticsearch
  module API
    module CCR
      module Actions
        # Remove the retention leases a follower index holds on a leader index
        #
        # @option arguments [String] :index The leader index name (*Required*)
        # @option arguments [Hash] :body The follower cluster, index, index UUID and remote cluster (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ccr-post-forget-follower.html
        #
        def forget_follower(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index) || arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'index' or 'body' missing")
          end
          valid_params = [:timeout]

          index = arguments.delete(:index)
          raise ArgumentError.new("Argument 'index' must be a single index name") unless index.is_a?(String)
          body = arguments.delete(:body)

          method = "POST"
          path = Utils.__pathify(Utils.__single_name(index, "index"), "_ccr", "forget_follower")
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
