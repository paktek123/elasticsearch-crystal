module Elasticsearch
  module API
    module Snapshot
      module Actions; end

      # Client for the "snapshot" namespace (includes the {Snapshot::Actions} methods).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/snapshot-restore.html
      class SnapshotClient < Common::Client
        include Snapshot::Actions
      end
    end
  end
end
