module Elasticsearch
  module API
    module DanglingIndices
      module Actions
        # Permanently delete a dangling index
        #
        # @option arguments [String] :index_uuid UUID of the dangling index, see `list_dangling_indices` (*Required*)
        # @option arguments [Boolean] :accept_data_loss Must be exactly `true`: the data cannot be recovered (*Required*)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @raise [ArgumentError] unless `:accept_data_loss` is `true`; no request is sent
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-dangling-indices-delete-dangling-index
        #
        def delete_dangling_index(arguments = {} of Symbol => String)
          if !arguments.has_key?(:index_uuid)
            raise ArgumentError.new("Required argument 'index_uuid' missing")
          end
          unless arguments[:accept_data_loss]? == true
            raise ArgumentError.new("Argument 'accept_data_loss' must be true")
          end
          valid_params = [:accept_data_loss, :master_timeout, :timeout]

          arguments = arguments.dup
          index_uuid = Utils.__path_segment(arguments.delete(:index_uuid), "index_uuid")
          method = "DELETE"
          path = Utils.__pathify("_dangling", index_uuid)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
