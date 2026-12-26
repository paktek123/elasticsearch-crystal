module Elasticsearch
  module API
    module Esql
      module Actions
        # Delete ES|QL data sources. Delete the datasets that use them first (ES 9.5+, experimental)
        #
        # @option arguments [String, Array] :name Data source names, comma-separated or an array (*Required*)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node (default: 30s)
        # @option arguments [Time] :timeout Period to wait for the request to complete (default: 30s)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-esql-delete-data-source
        #
        def delete_data_source(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end

          arguments = arguments.clone
          name = arguments.delete(:name)

          method = "DELETE"
          path = Utils.__pathify "_query/data_source", Utils.__name_list(name, "name", wildcards: false)
          params = Utils.__validate_and_extract_params arguments, [:master_timeout, :timeout]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
