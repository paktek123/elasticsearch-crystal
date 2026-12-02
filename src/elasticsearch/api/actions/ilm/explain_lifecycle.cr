module Elasticsearch
  module API
    module ILM
      module Actions
        # Show the current lifecycle status of one or more indices
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/index-lifecycle-management-api.html
        #
        def explain_lifecycle(arguments = {} of Symbol => String)
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          valid_params = [:only_errors, :only_managed, :master_timeout]

          index = arguments.delete(:index) || ""

          method = "GET"
          path = Utils.__pathify(Utils.__listify(index.as(String)), "_ilm", "explain")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
