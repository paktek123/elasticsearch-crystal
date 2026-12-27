module Elasticsearch
  module API
    module Indices
      module Actions
        # Create or update an index template.
        #
        # @example Create a template for all indices starting with `logs-`
        #
        #     client.indices.put_template name: 'foo',
        #                                 body: { template: 'logs-*', settings: { 'index.number_of_shards' => 1 } }
        #
        # @option arguments [String] :name The name of the template (*Required*)
        # @option arguments [Hash] :body The template definition (*Required*)
        # @option arguments [Boolean] :create Whether the index template should only be added for a new one, #                                     or can also replace an existing one (default: false)
        # @option arguments [Number] :order The order for this template when merging multiple matching ones
        #                                   (higher numbers are merged later, overriding the lower numbers)
        # @option arguments [Time] :master_timeout Specify timeout for connection to master
        # @option arguments [String] :cause User-defined reason for the change
        #
        # @see http://www.elasticsearch.org/guide/reference/api/admin-indices-templates/
        #
        def put_template(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'name' or 'body' missing")
          end
          valid_params = [:create, :order, :cause, :master_timeout]

          method = "PUT"
          path = Utils.__pathify "_template", Utils.__escape(arguments[:name].as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
