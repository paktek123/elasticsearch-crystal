module Elasticsearch
  module API
    module Esql
      module Actions
        # Get ES|QL views (ES 9.4+)
        #
        # @option arguments [String, Array] :name View names, comma-separated or an array (default: all views)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-esql-get-view
        #
        def get_view(arguments = {} of Symbol => String)
          arguments = arguments.clone
          name = arguments.delete(:name)

          method = "GET"
          path = name.nil? ? "_query/view" : Utils.__pathify("_query/view", Utils.__name_list(name, "name"))
          params = Utils.__validate_and_extract_params arguments, [] of Symbol

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
