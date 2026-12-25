module Elasticsearch
  module API
    module SearchableSnapshots
      module Actions; end

      # Client for the "searchable_snapshots" namespace (includes the {SearchableSnapshots::Actions} methods).
      #
      # Needs an Enterprise or trial license.
      #
      # See https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-searchable_snapshots
      class SearchableSnapshotsClient < Common::Client
        include SearchableSnapshots::Actions
      end
    end
  end
end
