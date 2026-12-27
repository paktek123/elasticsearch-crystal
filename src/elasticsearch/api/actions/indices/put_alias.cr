module Elasticsearch
  module API
    module Indices
      module Actions
        # Create or update a single index alias.
        #
        # @example Create an alias for current month
        #
        #     client.indices.put_alias index: 'logs-2013-06', name: 'current-month'
        #
        # @example Create an alias for multiple indices
        #
        #     client.indices.put_alias index: 'logs-2013-06', name: 'year-2013'
        #     client.indices.put_alias index: 'logs-2013-05', name: 'year-2013'
        #
        # See the {Indices::Actions#update_aliases} for performing operations with index aliases in bulk.
        #
        # @option arguments [String] :index The name of the index with an alias
        # @option arguments [String] :name The name of the alias to be created or updated
        # @option arguments [Hash] :body The settings for the alias, such as `routing` or `filter`
        # @option arguments [Time] :timeout Explicit timestamp for the document
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        #
        # @see http://www.elasticsearch.org/guide/reference/api/admin-indices-aliases/
        #
        def put_alias(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :index, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:timeout, :master_timeout]

          method = "PUT"

          path = Utils.__pathify Utils.__listify(Utils.__list_names(arguments[:index], "index", required: true)), "_alias", Utils.__escape(arguments[:name].as(String))

          params = Utils.__validate_and_extract_params arguments, valid_params
          if arguments.has_key? :body
            body = arguments[:body]
          else
            body = nil
          end

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
