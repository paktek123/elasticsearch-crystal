module Elasticsearch
  module API
    module Esql
      module Actions
        # Create or update an ES|QL dataset (ES 9.5+, experimental)
        #
        # @option arguments [String] :name The dataset name (*Required*)
        # @option arguments [Hash] :body The dataset definition (*Required*): `data_source` and `resource`,
        #                                and optionally `description`, `mappings` and `settings`
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node (default: 30s)
        # @option arguments [Time] :timeout Period to wait for the request to complete (default: 30s)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-esql-put-dataset
        #
        def put_dataset(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          raise ArgumentError.new("Required argument 'body' missing") if arguments[:body]?.nil?

          arguments = arguments.clone
          name = arguments.delete(:name)
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify "_query/dataset", Utils.__path_segment(name, "name")
          params = Utils.__validate_and_extract_params arguments, [:master_timeout, :timeout]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
