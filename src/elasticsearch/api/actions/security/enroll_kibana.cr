module Elasticsearch
  module API
    module Security
      module Actions
        # Get the settings a Kibana instance needs to connect to a cluster with
        # auto-configured security (Elasticsearch 8.0+). Meant for internal use by
        # Kibana. The response holds a service account token: do not log it
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-kibana-enrollment.html
        #
        def enroll_kibana(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("GET", "_security/enroll/kibana", params, nil).body
        end
      end
    end
  end
end
