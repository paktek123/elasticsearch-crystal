module Elasticsearch
  module API
    module CCR
      module Actions
        # Get information about one or more follower indices
        #
        # @option arguments [String,Array] :index The follower index name(s) (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ccr-get-follow-info.html
        #
        def follow_info(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          valid_params = [:master_timeout]

          index = arguments.delete(:index)

          method = "GET"
          path = Utils.__pathify(Utils.__required_path_list(index, "index"), "_ccr", "info")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
