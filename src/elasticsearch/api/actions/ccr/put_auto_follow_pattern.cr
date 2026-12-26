module Elasticsearch
  module API
    module CCR
      module Actions
        # Create or update an auto-follow pattern
        #
        # @option arguments [String] :name The name of the auto-follow pattern (*Required*)
        # @option arguments [Hash] :body The remote cluster and the index patterns to follow (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-ccr-put-auto-follow-pattern
        #
        def put_auto_follow_pattern(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name) || arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'name' or 'body' missing")
          end
          valid_params = [:master_timeout]

          arguments = arguments.dup
          name = Utils.__path_segment(arguments.delete(:name), "name")
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify("_ccr", "auto_follow", name)
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
