module Elasticsearch
  module API
    module Esql
      module Actions
        # Get ES|QL datasets (ES 9.5+, experimental)
        #
        # @option arguments [String, Array] :name Dataset names or wildcard patterns, comma-separated or an
        #                                       array (default: all datasets)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node (default: 30s)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-esql-get-dataset
        #
        def get_dataset(arguments = {} of Symbol => String)
          arguments = arguments.clone
          name = arguments.delete(:name)

          method = "GET"
          path = name.nil? ? "_query/dataset" : Utils.__pathify("_query/dataset", Utils.__name_list(name, "name"))
          params = Utils.__validate_and_extract_params arguments, [:master_timeout]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
