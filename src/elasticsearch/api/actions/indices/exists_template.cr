module Elasticsearch
  module API
    module Indices
      module Actions
        # Return true if the specified index template exists, false otherwise.
        #
        #     client.indices.exists_template? name: 'mytemplate'
        #
        # @option arguments [String] :name The name of the template (*Required*)
        # @option arguments [Boolean] :local Return local information, do not retrieve the state from master node (default: false)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Boolean] :flat_settings Return settings in flat format
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/indices-templates.html
        #
        def exists_template(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:local, :master_timeout, :flat_settings]

          method = "HEAD"
          path = Utils.__pathify "_template", Utils.__escape(arguments[:name].as(String))

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          begin
            perform_request(method, path, params, body).status == 200
          rescue Elasticsearch::NotFoundError
            false
          end
        end
      end
    end
  end
end
