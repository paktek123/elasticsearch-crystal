module Elasticsearch
  module API
    module Ssl
      module Actions; end

      # Client for the "ssl" namespace (includes the {Ssl::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-ssl.html
      class SslClient < Common::Client
        include Ssl::Actions
      end
    end
  end
end
