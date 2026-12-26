module Elasticsearch
  module API
    module Logstash
      module Actions; end

      # Client for the "logstash" namespace (includes the {Logstash::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/logstash-apis.html
      class LogstashClient < Common::Client
        include Logstash::Actions
      end
    end
  end
end
