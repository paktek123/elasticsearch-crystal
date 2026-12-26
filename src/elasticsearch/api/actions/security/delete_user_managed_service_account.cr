module Elasticsearch
  module API
    module Security
      module Actions
        # Delete a user-managed service account (Elasticsearch 9.6+). *namespace* and
        # *service* are required. An account that still has tokens is only deleted with
        # `force`, which leaves the tokens behind
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-delete-user-managed-service-account
        #
        def delete_user_managed_service_account(arguments = {} of Symbol => String)
          if arguments[:namespace]?.to_s.blank?
            raise ArgumentError.new("Required argument 'namespace' missing")
          end
          if arguments[:service]?.to_s.blank?
            raise ArgumentError.new("Required argument 'service' missing")
          end
          namespace = Utils.__path_segment(arguments[:namespace], "namespace")
          service = Utils.__path_segment(arguments[:service], "service")
          path = "_security/service/#{namespace}/#{service}"
          valid_params = [:refresh, :force]
          params = Utils.__validate_and_extract_params arguments.reject(:namespace, :service), valid_params

          perform_request("DELETE", path, params, nil).body
        end
      end
    end
  end
end
