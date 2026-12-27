module Elasticsearch
  module API
    module Indices
      module Actions
        # Delete a single index alias.
        #
        # @example Delete an alias
        #
        #     client.indices.delete_alias index: 'foo', name: 'bar'
        #
        # See the {Indices::Actions#update_aliases} for performing operations with index aliases in bulk.
        #
        # @option arguments [String] :index The name of the index with an alias (*Required*)
        # @option arguments [String] :name The name of the alias to be deleted (*Required*)
        # @option arguments [Time] :timeout Explicit timestamp for the document
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        #
        # @see http://www.elasticsearch.org/guide/reference/api/admin-indices-aliases/
        #
        def delete_alias(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :index, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:index) || !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'index' and 'name' missing")
          end
          valid_params = [:timeout, :master_timeout]

          method = "DELETE"
          path = Utils.__pathify Utils.__escape(arguments[:index]), "_alias", Utils.__escape(arguments[:name])

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
