module Elasticsearch
  module API
    module CCR
      module Actions
        # Resume the replication of a paused follower index
        #
        # @option arguments [String] :index The follower index name (*Required*)
        # @option arguments [Hash] :body Optional replication settings
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ccr-post-resume-follow.html
        #
        def resume_follow(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          valid_params = [:master_timeout]

          index = arguments.delete(:index)
          raise ArgumentError.new("Argument 'index' must be a single index name") unless index.is_a?(String)
          body = arguments.delete(:body)

          method = "POST"
          path = Utils.__pathify(Utils.__single_name(index, "index"), "_ccr", "resume_follow")
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
