module Elasticsearch
  module API
    module SQL
      module Actions; end

      # Client for the "sql" namespace (includes the {SQL::Actions} methods)
      #
      class SQLClient < Common::Client
        include SQL::Actions
      end
    end
  end
end
