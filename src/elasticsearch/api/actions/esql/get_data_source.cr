module Elasticsearch
  module API
    module Esql
      module Actions
        # Get ES|QL data sources (ES 9.5+, experimental)
        #
        # @option arguments [String, Array] :name Data source names or wildcard patterns, comma-separated or an
        #                                       array (default: all data sources)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node (default: 30s)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-esql-get-data-source
        #
        def get_data_source(arguments = {} of Symbol => String)
          arguments = arguments.clone
          name = arguments.delete(:name)

          method = "GET"
          path = name.nil? ? "_query/data_source" : Utils.__pathify("_query/data_source", Utils.__name_list(name, "name"))
          params = Utils.__validate_and_extract_params arguments, [:master_timeout]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
