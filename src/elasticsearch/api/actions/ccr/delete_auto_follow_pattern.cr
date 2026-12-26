module Elasticsearch
  module API
    module CCR
      module Actions
        # Delete an auto-follow pattern
        #
        # @option arguments [String] :name The name of the auto-follow pattern (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-ccr-delete-auto-follow-pattern
        #
        def delete_auto_follow_pattern(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:master_timeout]

          arguments = arguments.dup
          name = Utils.__path_segment(arguments.delete(:name), "name")

          method = "DELETE"
          path = Utils.__pathify("_ccr", "auto_follow", name)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
