module Elasticsearch
  module API
    module Security
      module Actions
        # Create or replace a user-managed service account (Elasticsearch 9.6+).
        # *namespace*, *service* and *body* (with `roles`) are required. A replacement is
        # not a partial update: omitted fields get their defaults, so `enabled` is true
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-put-user-managed-service-account
        #
        def put_user_managed_service_account(arguments = {} of Symbol => String)
          if arguments[:namespace]?.to_s.blank?
            raise ArgumentError.new("Required argument 'namespace' missing")
          end
          if arguments[:service]?.to_s.blank?
            raise ArgumentError.new("Required argument 'service' missing")
          end
          if arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'body' missing")
          end
          namespace = Utils.__path_segment(arguments[:namespace], "namespace")
          service = Utils.__path_segment(arguments[:service], "service")
          path = "_security/service/#{namespace}/#{service}"
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments.reject(:namespace, :service, :body), valid_params

          perform_request("PUT", path, params, arguments[:body]?).body
        end
      end
    end
  end
end
