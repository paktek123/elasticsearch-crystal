module Elasticsearch
  module API
    module Esql
      module Actions
        # Create or update an ES|QL view (ES 9.4+)
        #
        # @option arguments [String] :name The view name (*Required*)
        # @option arguments [Hash] :body The view definition (*Required*): `query`, and optionally `description` (9.6+)
        # @option arguments [Boolean] :validate Return a warning if the view query fails analysis; the view
        #                                       is saved either way (ES 9.7+, default: false)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-esql-put-view
        #
        def put_view(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          raise ArgumentError.new("Required argument 'body' missing") if arguments[:body]?.nil?

          arguments = arguments.clone
          name = arguments.delete(:name)
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify "_query/view", Utils.__path_segment(name, "name")
          params = Utils.__validate_and_extract_params arguments, [:validate]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
