module Elasticsearch
  module API
    module Esql
      module Actions
        # Delete ES|QL views (ES 9.4+)
        #
        # @option arguments [String, Array] :name View names, comma-separated or an array (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-esql-delete-view
        #
        def delete_view(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end

          arguments = arguments.clone
          name = arguments.delete(:name)

          method = "DELETE"
          path = Utils.__pathify "_query/view", Utils.__name_list(name, "name", wildcards: false)
          params = Utils.__validate_and_extract_params arguments, [] of Symbol

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
