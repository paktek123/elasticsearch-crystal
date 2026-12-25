module Elasticsearch
  module API
    module Security
      module Actions
        # Get all service accounts, those of *namespace*, or one *service* in it
        # (Elasticsearch 7.13+). `type` and `with_profile_uid` need Elasticsearch 9.6+
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-service-accounts.html
        #
        def get_service_accounts(arguments = {} of Symbol => String)
          if arguments.has_key?(:service) && !arguments.has_key?(:namespace)
            raise ArgumentError.new("Argument 'service' requires 'namespace'")
          end
          path = "_security/service"
          {:namespace, :service}.each do |part|
            path += "/#{Utils.__path_segment(arguments[part], part.to_s)}" if arguments.has_key?(part)
          end
          valid_params = [:type, :with_profile_uid]
          params = Utils.__validate_and_extract_params arguments.reject(:namespace, :service), valid_params

          perform_request("GET", path, params, nil).body
        end
      end
    end
  end
end
