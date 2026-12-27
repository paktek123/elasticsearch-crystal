module Elasticsearch
  module API
    module ML
      module Actions
        # Delete a datafeed
        #
        # @option arguments [String] :datafeed_id The datafeed ID (*Required*)
        # @option arguments [Boolean] :force Delete the datafeed even if it is started
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-datafeed
        #
        def delete_datafeed(arguments = {} of Symbol => String)
          datafeed_id = Utils.__path_segment(arguments[:datafeed_id]?, "datafeed_id")
          valid_params = [:force, :datafeed_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/datafeeds", datafeed_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:datafeed_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
